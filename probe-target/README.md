# Probe Target Host

從 repo 根目錄執行 `cd probe-target`。本指南先用外部 ping 確認封包是否抵達 Linux 目標主機，再說明 TCP、UDP 和常駐記錄。

## 三步確認外部 ping

1. 在 Linux 目標主機安裝工具。需要 Bash 4.4+、GNU coreutils、GNU awk（`gawk`）、`tcpdump` 和 `ip`（`iproute2` 提供）。macOS 只用於外部驗證，例如 ping 和 traceroute。

   ```bash
   sudo apt install -y gawk tcpdump
   ip -br -4 addr
   ```

2. 在目標主機開啟 `ipwatch`。從剛才的輸出找出接收探測的介面和 IPv4；如果主機經過 NAT，填入介面上的位址，不是外部測試使用的公網位址。`SOURCE_IP` 填外部測試機的來源 IPv4，也就是目標主機會看到的位址。

   ```bash
   read -r -p '接收探測的介面：' IFACE
   read -r -p '該介面上的 IPv4：' LOCAL_IP
   read -r -p '外部測試機的來源 IPv4：' SOURCE_IP
   sudo IPWATCH_IFACE="$IFACE" IPWATCH_HOST="$LOCAL_IP" tools/ipwatch "$SOURCE_IP"
   ```

3. 從另一台主機 ping 目標的可達 IPv4。確認外層與主機防火牆都允許來自該測試機的 ICMP echo。

   ```bash
   printf '目標主機的可達 IPv4：'
   read -r TARGET_IP
   ping -c 3 "$TARGET_IP"
   ```

`ipwatch` 的合成輸出範例：

```text
00:00:01.125  ← IN   ICMP -              ECHO-REQUEST  ping 請求
00:00:01.250  → OUT  ICMP -              ECHO-REPLY    ping 回應
```

`推論`：看到 `ECHO-REQUEST` 通常表示請求已抵達監看的介面；看到 `ECHO-REPLY` 則表示該介面有送出回應。若目標主機沒看到封包，先核對介面、兩端位址和 NAT，再檢查外層防火牆或路由。

`ipwatch` 會標示 1 秒內未觀察到回應的探測（`NO-RESPONSE`），並在沒有待回應探測且閒置 2 秒後印分隔線。可用 `IPWATCH_GAP` 調整閒置秒數。按 Ctrl+C 結束並查看統計。擷取無法啟動時，工具會顯示錯誤並以非零狀態結束。

## 驗證 TCP 和 UDP

外層防火牆影響封包能否抵達主機，主機防火牆影響封包抵達後如何處理。請從外部驗證；從主機或同一網路測試不一定經過相同路徑。

在使用 UFW 的目標主機上，先檢查規則與順序：

```bash
sudo ufw status numbered
```

若要讓 UDP traceroute 抵達終點，在外層防火牆允許測試來源到 UDP `33434–33534`。若這段埠沒有服務且被 UFW 丟棄，可新增拒絕規則，讓主機回 ICMP port unreachable，而不開放 UDP 服務。確認既有規則不會先攔截探測：

```bash
read -r -p '外部測試機的來源 IPv4：' SOURCE_IP
sudo ufw reject in proto udp from "$SOURCE_IP" to any port 33434:33534
```

保持 `ipwatch` 開啟。在外部 Linux 測試機執行下列指令；工具可能需要另外安裝。macOS 可用 `ping` 和 `traceroute` 做 ICMP 和預設 UDP 驗證。

```bash
read -r -p '目標主機的可達 IPv4：' TARGET_IP
sudo traceroute -I "$TARGET_IP"
nc -zv -w 3 "$TARGET_IP" 443
traceroute -n "$TARGET_IP"
```

| 測試 | `ipwatch` 可能看到 | 如何解讀 |
|---|---|---|
| ICMP traceroute | `ECHO-REQUEST` → `ECHO-REPLY` | 終點有回應；中間節點仍可能限速或不回應 |
| TCP 443 | `SYN` → `SYN-ACK` → `ACK`，或 `RST` | TCP 443 要有服務在該埠監聽，且防火牆放行，才會看到 `SYN-ACK`；`RST` 通常表示埠未開啟，也可能是防火牆主動拒絕 |
| UDP traceroute | `UDP-PROBE` → `PORT-UNREACH` | 通常表示探測抵達終點；沒看到回應時，檢查防火牆規則、ICMP 限速和回程路徑 |

若用 `mtr -u` 交叉驗證，先以 1 秒間隔測試，降低 ICMP 限速造成假性遺失的機率。`traceroute -U` 在部分 Linux 實作預設探測 UDP 53；若該埠有 DNS 服務，不要套用拒絕規則。進階對照測試可改測 TCP `8888` 等確認未開放的埠；`NO-RESPONSE` 只表示在觀察期限內未看到回應。

## 啟用常駐記錄

在使用 systemd 的 Linux 目標主機上，用 `sudo` 從可信任的 checkout 安裝。擷取和清理程式安裝到 root 擁有的 `/opt/probe-target`，unit 複製到 `/etc/systemd/system/`。可以重跑安裝；它會保留 `/etc/default/scanlog`。清理與擷取使用專用 `scanlog` 帳號，只有擷取服務有 `CAP_NET_RAW`。`scanlog-capture` 用 `flock`（`util-linux` 提供）避免兩個程序同時寫入。

```bash
sudo bash tools/scanlog/install
ip -br -4 addr
sudoedit /etc/default/scanlog
```

在 `/etc/default/scanlog` 填入剛查到的介面（`SCANLOG_IFACE`）和本機 IPv4（`SCANLOG_HOST`）。預設紀錄目錄是 `SCANLOG_DIR=/var/log/scanlog`，由 `scanlog` 帳號擁有。儲存後啟動服務與定時清理：

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now scanlog.service scanlog-prune.timer
sudo systemctl status scanlog.service scanlog-prune.timer
sudo journalctl -u scanlog.service -n 20
```

- **紀錄範圍**：TCP SYN（不含 ACK）、UDP、ICMP echo request。排除 link-local 來源的 TCP 179 與 UDP 來源埠 53、123。擷取可能因防火牆或封包丟棄而不完整。
- **檔案與上限**：`YYYY-MM-DD.log` 使用系統本地時間，TSV 欄位依序為時間、來源 IP、協定、目的埠或 `echo`。單日預設 50 MiB（`SCANLOG_MAXDAY`，以 bytes 設定）。上限包含 `# scanlog: capped`；空間不足以寫標記時不追加。調低上限不會截斷既有紀錄。
- **清理**：每天清理超過 30 天的紀錄，並將總量降至 200 MiB 以下；當天紀錄一律保留，因此可能超過總量限制。

若要改用其他目錄，先建立僅 `scanlog` 帳號可寫的實體目錄，再更新 `SCANLOG_DIR`。用 `sudo systemctl edit` 分別為 `scanlog.service` 和 `scanlog-prune.service` 加入 `[Service]`，以空的 `ReadWritePaths=` 清除預設，再用另一個 `ReadWritePaths=` 指定新目錄的絕對路徑。重新載入 unit 後重啟 `scanlog.service`。報表也須指定新目錄。

若從舊版的 `systemctl link` 安裝升級，先停止舊的 `scanlog.service` 和 `scanlog-prune.timer`。備份舊紀錄，並確認要保留的日誌可由 `scanlog` 帳號讀寫。完成新版安裝與設定後，用 `sudo systemctl reenable scanlog.service scanlog-prune.timer` 更新啟用連結，再啟動服務與 timer。

## 查看探測報表

首次執行先用不連外的模式。報表顯示前 15 名來源、前 15 名目的埠和每小時分布。

```bash
sudo tools/scanreport --no-asn
sudo tools/scanreport 7d
sudo tools/scanreport 2026-12-01
```

不指定日期時查詢今天。`Nd` 包含今天，最多 366 天。若改過紀錄目錄，用 `--dir` 指定。權限不足時，請用 `sudo` 或改用有權限的帳號。

只有加上 `--asn` 才會透過 `nc`（Ubuntu 的 `netcat-openbsd`）將前 15 名中未快取的來源 IP 送到外部 WHOIS 服務。先確認可以分享這些來源 IP 再開啟。預設快取在 `/var/cache/scanlog/asn.tsv`，權限 `0600`；可用 `SCANREPORT_CACHE` 指定其他位置。

## 執行測試

```bash
sudo bash tools/tests/run.sh
```

測試在 Linux 上執行，使用合成封包與暫存目錄，不連外。
