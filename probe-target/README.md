# Probe Target Host

一台**專門讓外部探測路由**的主機（traceroute、mtr、ping、TCP/UDP 探測），要讓探測正常抵達終點，需要哪些設定、怎麼驗證，以及怎麼觀察「誰在探測」。

範例中的主機 IP 用 `203.0.113.10`（文件專用位址），請用本 repo 的慣例替換：

```bash
find . -type f -print0 | xargs -0 sed -i 's/203.0.113.10/<你的主機IP>/g'
```

## 1. 防火牆要分兩層看

```
外部探測 ──▶ 雲端防火牆（Vultr Firewall Group／Azure NSG） ──▶ 主機防火牆（UFW） ──▶ 核心回應
```

- **雲端防火牆先擋**：沒放行的封包根本到不了主機，主機上任何工具都看不到。
- **主機防火牆預設 DROP**：會靜默丟棄封包，不回任何 ICMP，所以 traceroute 的最後一跳一直顯示 `* * *`。
- 從主機內部的容器打自己的公網 IP，只會經過主機防火牆，**測不到雲端防火牆那一層**。最終一定要從外部實測。

## 2. 為什麼 UDP traceroute 到不了終點

| 工具 | 探測方式 | 終點要回什麼才算抵達 |
|---|---|---|
| `traceroute`（Linux/macOS 預設）、`mtr -u` | UDP，目的埠從 33434 起遞增 | ICMP **port unreachable** |
| `traceroute -U`（Linux） | UDP，**固定打 53** | ICMP port unreachable |
| `traceroute -I`、`mtr`（預設）、Windows `tracert` | ICMP echo | echo reply |
| `traceroute -T`、`mtr -T`、`tcptraceroute` | TCP SYN（預設 80） | SYN-ACK 或 RST |

UFW 預設 DROP 的情況下，UDP 探測被靜默丟棄，終點不會回 port unreachable。

**解法：用 REJECT 而不是 ALLOW**，讓核心回 ICMP port unreachable，又不開放任何服務：

```bash
ufw reject proto udp to any port 33434:33534 comment 'UDP traceroute'
ufw reject proto udp to any port 53 comment 'traceroute -U default port'
```

雲端防火牆也要放行同樣的範圍（Inbound：UDP 33434-33534、UDP 53；ICMP；TCP 80/443）。

注意事項：
- **ICMP 錯誤訊息有限速**：`net.ipv4.icmp_ratelimit=1000`，ratemask 涵蓋 type 3、4、11、12。高頻率探測（例如 `mtr -i 0.2`）會出現 40–60% 的假性遺失，用預設的 1 秒間隔就是 0%。echo reply（type 0）不受這個限制。
- UDP 探測的埠如果超出 33434–33534（例如跳數多、每跳探測次數多，或用 `-p` 指定其他埠），封包仍然會被丟棄。
- REJECT 讓掃描的人看到「closed」而不是「filtered」，會多透露一點資訊；但它不會放大流量（ICMP 回應和收到的探測一樣小、一對一，而且有限速）。
- 主機對外查詢 DNS 不受影響，因為回應封包屬於已建立的連線，在使用者規則之前就會被放行。

## 3. 從外部驗證

在主機上開觀察視窗：`sudo ./ipwatch <測試機公網IP>`，然後到外部測試機執行：

| # | 測試 | 指令 | 外部預期結果 | ipwatch 應該看到 |
|---|---|---|---|---|
| 1 | ping | `ping -c 3 203.0.113.10` | 3 個回應 | ECHO-REQUEST → ECHO-REPLY |
| 2 | ICMP traceroute | `sudo traceroute -I 203.0.113.10` | 最後一跳是 203.0.113.10 | 同上 |
| 3 | TCP 443 | `nc -zv -w3 203.0.113.10 443` | open | SYN → SYN-ACK → ACK |
| 4 | TCP mtr | `sudo mtr -T -P 443 -n -c 10 -r 203.0.113.10` | 最後一跳 0% 遺失 | SYN / SYN-ACK |
| 5 | UDP traceroute | `traceroute -n 203.0.113.10` | 最後一跳是 203.0.113.10 | UDP-PROBE → PORT-UNREACH |
| 6 | traceroute -U | `sudo traceroute -U -n 203.0.113.10` | 同上 | 同上（udp/53） |
| 7 | UDP mtr | `sudo mtr -u -P 33434 -n -c 10 -r 203.0.113.10` | 最後一跳 0% 遺失 | 同上 |
| 8 | 對照組 | `nc -zv -w3 203.0.113.10 8888` | timeout | SYN → NO-RESPONSE |

判斷問題出在哪一層：
- ipwatch **什麼都沒看到** → 封包在雲端防火牆就被擋了。
- ipwatch 看到 `UDP-PROBE` 但**沒有** `PORT-UNREACH`／`NO-RESPONSE` → 問題在主機防火牆。
- 中間節點出現 `???` 很常見（路由器限制回應速率），只要最後一跳正常就算通。

Windows：ping 和 `tracert` 只能驗證 ICMP；TCP 可以用 `Test-NetConnection 203.0.113.10 -Port 443`；UDP 請在 WSL 裡測。

## 4. 觀察工具（[tools/](tools/)）

需求：bash、GNU awk（gawk）、tcpdump、nc；需要 root 權限。

### ipwatch：即時查看單一 IP 的封包往來

```bash
sudo tools/ipwatch <IPv4> [埠]
```

在防火牆**之前**監聽雙向流量，逐封包翻譯成中文說明。探測 1 秒內沒有回應時標示 `NO-RESPONSE`；封包停止 2 秒會印一行 `-----`，區分不同組的測試；按 Ctrl+C 結束時，印出依埠統計。

```
00:23:43.496  ← IN   ICMP -              ECHO-REQUEST  ping 請求
00:23:43.496  → OUT  ICMP -              ECHO-REPLY    ping 回應
--------------------------------------------------------------------------------
00:23:49.499  ← IN   TCP  35013 -> 443   SYN           連線請求
00:23:49.499  → OUT  TCP  443 -> 35013   SYN-ACK       主機已回應
00:23:49.499  ← IN   TCP  35013 -> 443   ACK           三向交握完成
--------------------------------------------------------------------------------
00:23:55.764  ← IN   UDP  33830 -> 53    UDP-PROBE     UDP 探測
00:23:55.764  → OUT  ICMP udp/53         PORT-UNREACH  traceroute 抵達終點（port unreachable）
00:23:57.810  ← IN   TCP  39249 -> 8888  SYN           連線請求
00:23:58.810  ⚠      TCP  -> 8888        NO-RESPONSE   無回應（可能被 UFW 丟棄）
```

環境變數：
- `IPWATCH_IFACE`：要監聽的介面，預設 `enp1s0`
- `IPWATCH_HOST`：本機 IP，預設 `203.0.113.10`
- `IPWATCH_GAP`：分隔線的閒置秒數，預設 `2`

tcpdump 無法啟動時（例如介面名稱錯誤）會直接報錯並以 exit 1 結束，不會一直卡著沒有輸出，被誤以為「沒有封包」。

### scanlog：常駐記錄所有連入探測

UFW 的 LOG 規則每分鐘最多記 3 筆，會被截斷，而且只記被擋的封包；雲端業者的 BGP 雜訊（例如 Vultr 的 `169.254.169.x` 打 TCP 179）還可能占掉 95% 的額度。scanlog 改用 tcpdump 記錄所有通過雲端防火牆的連入嘗試，不抽樣。

```bash
sudo ln -s "$PWD/tools" /root/tools      # unit 檔案指向 /root/tools，或者自行修改 ExecStart
sudo systemctl link /root/tools/scanlog/scanlog.service /root/tools/scanlog/scanlog-prune.service /root/tools/scanlog/scanlog-prune.timer
sudo systemctl enable --now scanlog.service scanlog-prune.timer
```

- 記錄範圍：TCP SYN（不含 ACK）、UDP、ICMP echo；排除 BGP 雜訊和 DNS／NTP 的回應封包
- 檔案：`/var/log/scanlog/YYYY-MM-DD.log`，TSV 格式，欄位依序是本地時間、來源 IP、協定、埠或 `echo`
- 清理：每天執行，保留 30 天，總量上限 200 MB，今天的檔案一律保留
- 單日上限：每天的檔案最多 50 MB（`SCANLOG_MAXDAY`）。達到上限時寫一行標記，當天其餘的紀錄就略過，避免掃描洪水塞爆磁碟
- tcpdump 的訊息（介面錯誤、kernel drop 統計）會寫進 `journalctl -u scanlog`
- 實際資料量：約每分鐘 7 筆，一天不到 1 MB

### scanreport：誰在探測這台主機

```bash
tools/scanreport              # 今天
tools/scanreport 2026-12-01   # 指定日期
tools/scanreport 7d           # 最近 7 天
tools/scanreport --no-asn     # 不查 ASN，完全不連外
```

報表內容：前 15 名來源（附 ASN 和組織，透過 Team Cymru whois 批次查詢並快取）、前 15 名目的埠、每小時分布。

### 測試

```bash
bash tools/tests/run.sh
```

測試樣本取自真實 tcpdump 輸出，IP 已改為文件專用位址。
