# 2ping

## 一句話

用 2ping 透過 UDP 量測兩台主機之間的來回延遲，並判斷掉包方向。

## 什麼時候用

- 想比較公網和私網路徑的來回延遲。
- 想知道探測是送往伺服器時掉包，還是回覆途中掉包。
- 想在一般 ICMP `ping` 被擋時，確認兩端的 UDP 路徑。

## 30 秒上手

先在兩台主機安裝 2ping（見[安裝方式](#安裝方式)），並允許客戶端連到伺服器的 `15998/udp`。

在伺服器執行下列指令，測完可按 `Ctrl+C` 停止。如果 `systemctl is-active 2ping.service` 顯示服務已在執行，略過這一步。

```bash
2ping --listen --port 15998
```

在客戶端的 repo 根目錄執行下列指令。把 `TARGET` 換成伺服器位址。

```bash
TARGET=203.0.113.10 ./2ping/run.sh ping
```

預設送出 5 次探測。先看 `ping loss` 和 `rtt` 的 `avg`，有掉包時再看方向統計。

## 常用範例

以下指令都在客戶端的 repo 根目錄執行。

| 我想… | 指令 | 白話說明 |
| --- | --- | --- |
| 看來回延遲和掉包 | `TARGET=203.0.113.10 ./2ping/run.sh ping` | 以固定間隔送出 5 次 UDP 探測。 |
| 依延遲調整探測間隔 | `TARGET=10.0.0.10 COUNT=20 ./2ping/run.sh adaptive` | 依來回延遲調整間隔，共送出 20 次探測。 |
| 扣除對端處理時間 | `TARGET=203.0.113.10 COUNT=1000 ./2ping/run.sh adjusted` | 以自適應間隔探測 1000 次，從來回延遲扣除對端處理時間。 |
| 查詢可調參數 | `./2ping/run.sh --help` | 顯示各模式與環境變數的預設值，不會開始量測。 |

## 看懂輸出

下列是探測摘要範例；數字是示意值。

```text
5 pings transmitted, 5 received, 0% ping loss, time 4s 2ms
0 outbound ping losses (0%), 0 inbound (0%), 0 undetermined (0%)
rtt min/avg/ewma/max/mdev = 0.148/0.203/0.181/0.303/0.049 ms
```

| 欄位 | 怎麼看 |
| --- | --- |
| `pings transmitted`／`received` | 送出的探測次數與收到的回覆次數。 |
| `ping loss`／`time` | 先看未收到回覆的比例；`time` 是本次量測經過的時間。 |
| `outbound`／`inbound`／`undetermined` | 分別是去程、回程或無法判定方向的掉包次數與比例。 |
| `rtt min/avg/ewma/max/mdev` | 依序是來回延遲的最小值、平均值、指數加權移動平均值、最大值與標準差，單位都是毫秒。 |

## 安裝方式

Ubuntu 直接安裝與遠端安裝支援 22.04 和 24.04，兩端都需要安裝。APT 套件位於 `universe`。

| 方式 | 指令與用途 |
| --- | --- |
| Ubuntu 直接安裝 | 在 repo 根目錄執行 `sudo ./install.sh 2ping`；伺服器要安裝並啟動本 repo 的常駐服務時，改用 `sudo ./install.sh 2ping --service`。 |
| 遠端安裝 | 執行 `curl -fsSL https://raw.githubusercontent.com/pichuang/azure-network-measurement/main/install.sh \| sudo bash -s -- 2ping`，把 repo 安裝檔放到 `/opt/azure-network-measurement` 並安裝 2ping。 |
| Docker | 預期可用 `docker run --rm -it --network host ghcr.io/pichuang/anm-2ping --count 5 203.0.113.10`，從容器測已啟動的伺服器。映像在 M3 發布，尚未可用。 |
| 離線安裝 | 在有網路且裝有 Podman 或 Docker 的主機執行 `./install.sh bundle 2ping --ubuntu 24.04 --arch amd64`，把 `dist/anm-2ping-ubuntu24.04-amd64.tar.gz` 複製到目標主機的目前資料夾，再執行 `mkdir -p anm-2ping-offline && tar -xzf anm-2ping-ubuntu24.04-amd64.tar.gz -C anm-2ping-offline && cd anm-2ping-offline && sudo ./install.sh 2ping --offline`。打包時請選與目標相同的 Ubuntu 版本和架構。 |

遠端安裝若要固定版本，把以下的 `ref` 換成要使用的 Git 標籤，讓腳本與 repo 封存檔使用同一個版本。

```bash
ref=main
curl -fsSL "https://raw.githubusercontent.com/pichuang/azure-network-measurement/$ref/install.sh" | sudo ANM_REF="$ref" bash -s -- 2ping
```

## 常駐服務

在伺服器的 repo 根目錄執行 `sudo ./install.sh 2ping --service`，會安裝本 repo 的 `2ping.service`、立即啟動並設定開機自動啟動。離線包可用 `sudo ./install.sh 2ping --offline --service`。服務監聽 `15998/udp`。

Ubuntu 套件也提供同名服務，可能已自動啟動。若它原先就在執行，安裝本 repo 的服務後，執行 `sudo systemctl restart 2ping.service` 以套用新設定。

| 動作 | 指令 | 用途 |
| --- | --- | --- |
| 啟動 | `sudo systemctl start 2ping.service` | 讓伺服器開始回覆探測。 |
| 停止 | `sudo systemctl stop 2ping.service` | 停止目前的服務，不更改開機設定。 |
| 查看狀態 | `systemctl status --no-pager 2ping.service` | 確認服務是否正在執行。 |
| 查看日誌 | `sudo journalctl -u 2ping.service -n 50 --no-pager` | 查看最近 50 筆服務日誌。 |

## 常見問題

**客戶端沒有收到回覆？** 確認 `TARGET` 和 `PORT` 指向正確的伺服器。在伺服器執行 `ss -lun 'sport = :15998'` 檢查是否正在監聽；使用常駐服務時，再用 `systemctl status --no-pager 2ping.service` 查看狀態。

**防火牆要開哪個埠？** 若使用 UFW，在伺服器執行 `sudo ufw status verbose`，確認允許測試客戶端連入 `15998/udp`，並檢查雲端網路安全規則。2ping 用的是 UDP，開 TCP 或允許 ICMP 並不能代替這條規則。

**遇到權限錯誤？** 用 `id -u` 查目前是否為 root（輸出 `0`），安裝套件或變更 systemd 服務時請用 `sudo`。執行 `run.sh` 或直接監聽 `15998/udp` 不需要 root 權限；自訂監聽埠時，優先選 `1024` 以上的埠。
