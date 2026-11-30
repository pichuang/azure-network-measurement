# iperf3

## 一句話

用 iperf3 量測兩台主機之間的 TCP 或 UDP 吞吐量，並檢查重傳或掉包。

## 什麼時候用

- 想比較兩條網路路徑的傳輸速度。
- 想知道客戶端送往伺服器和反方向的速度是否不同。
- 想確認以指定的 UDP 速率傳送資料時會不會掉包。

## 30 秒上手

先在兩台主機安裝 iperf3（見[安裝方式](#安裝方式)）。伺服器要先允許客戶端連到 `5201/tcp`。

在伺服器執行下列指令，讓 iperf3 開始接收測試連線，測完可按 `Ctrl+C` 停止。已啟用常駐服務時，略過這一步。

```bash
iperf3 -s
```

在客戶端的 repo 根目錄執行下列指令。把 `TARGET` 換成伺服器位址。

```bash
TARGET=203.0.113.10 ./iperf3/run.sh tcp
```

指令從客戶端送出 10 秒的 TCP 流量；結束後看 `receiver` 那一列的 `Bitrate`。

## 常用範例

以下指令都在客戶端的 repo 根目錄執行。

| 我想… | 指令 | 白話說明 |
| --- | --- | --- |
| 測客戶端送往伺服器的速度 | `TARGET=203.0.113.10 ./iperf3/run.sh tcp` | 從客戶端傳送 10 秒的 TCP 流量。 |
| 測伺服器送往客戶端的速度 | `TARGET=203.0.113.10 TIME=20 ./iperf3/run.sh reverse` | 讓伺服器往客戶端傳送 20 秒的 TCP 流量。 |
| 檢查指定 UDP 速率下的掉包 | `TARGET=203.0.113.10 BANDWIDTH=20M ./iperf3/run.sh udp` | 以 20 Mbit/s 傳送 UDP 資料，查看接收端收到多少、掉了多少。 |
| 測多條 TCP 串流的總速度 | `TARGET=203.0.113.10 PARALLEL=4 ./iperf3/run.sh parallel` | 同時跑 4 條串流，看 `[SUM]` 的總速度。 |
| 查詢可調參數 | `./iperf3/run.sh --help` | 顯示各模式與環境變數的預設值，不會開始量測。 |

## 看懂輸出

下列是 TCP 測試的摘要範例；數字是示意值。

```text
[ ID] Interval           Transfer     Bitrate         Retr
[  5]   0.00-10.00  sec   113 MBytes  94.8 Mbits/sec    3             sender
[  5]   0.00-10.00  sec   112 MBytes  94.0 Mbits/sec                  receiver
```

| 欄位 | 怎麼看 |
| --- | --- |
| `ID` | 串流編號；多串流時用 `[SUM]` 看加總。 |
| `Interval` | 這列涵蓋的量測時間；範例是第 0 到 10 秒。 |
| `Transfer` | 這段時間送出或收到的資料量，以位元組為單位。 |
| `Bitrate` | 平均每秒傳輸的位元數；範例中接收端實際收到的平均速率是 94.0 Mbit/s。 |
| `Retr` | TCP 傳送端重傳的次數；接收端不顯示這一欄的值。 |
| `sender`／`receiver` | 最後一欄標示結果來自傳送端或接收端；看實際收到的吞吐量時，先看 `receiver`。 |

UDP 結果另外會列出 `Jitter`（封包到達間隔的變動量，單位為毫秒）和 `Lost/Total Datagrams`（遺失封包數／總封包數與掉包比例）。先看 `receiver` 的掉包比例和 `Bitrate`。

## 安裝方式

從下表選一種方式。Ubuntu 直接安裝與遠端安裝支援 22.04 和 24.04。

| 方式 | 指令與用途 |
| --- | --- |
| Ubuntu 直接安裝 | 有 Git 的主機可貼上 `git clone https://github.com/pichuang/azure-network-measurement.git && cd azure-network-measurement && sudo ./install.sh iperf3`，下載 repo 並安裝 iperf3。已有 repo 時只需在根目錄執行 `sudo ./install.sh iperf3`；伺服器要常駐時改用 `sudo ./install.sh iperf3 --service`。 |
| 遠端安裝 | 執行 `curl -fsSL https://raw.githubusercontent.com/pichuang/azure-network-measurement/main/install.sh \| sudo bash -s -- iperf3`，把 repo 安裝檔放到 `/opt/azure-network-measurement` 並安裝 iperf3。 |
| Docker | 預期可用 `docker run --rm -it --network host ghcr.io/pichuang/anm-iperf3 -c 203.0.113.10`，從容器測已啟動的伺服器。M3 發布映像前尚未可用。 |
| 離線安裝 | 在有網路且裝有 Podman 或 Docker 的主機執行 `./install.sh bundle iperf3 --ubuntu 24.04 --arch amd64`，把 `dist/anm-iperf3-ubuntu24.04-amd64.tar.gz` 複製到目標主機並放在目前資料夾，再執行 `mkdir -p anm-iperf3-offline && tar -xzf anm-iperf3-ubuntu24.04-amd64.tar.gz -C anm-iperf3-offline && cd anm-iperf3-offline && sudo ./install.sh iperf3 --offline`。打包時請選與目標相同的 Ubuntu 版本和架構。 |

遠端安裝若要固定版本，把以下的 `ref` 換成要使用的 Git 標籤。下載腳本和 repo 封存檔會使用同一個版本。

```bash
ref=main
curl -fsSL "https://raw.githubusercontent.com/pichuang/azure-network-measurement/$ref/install.sh" | sudo ANM_REF="$ref" bash -s -- iperf3
```

## 常駐服務

在伺服器的 repo 根目錄執行 `sudo ./install.sh iperf3 --service`，會安裝並立即啟動 `iperf3.service`，也會設定開機自動啟動。離線包可改用 `sudo ./install.sh iperf3 --offline --service`。服務監聽 `5201`。

| 動作 | 指令 | 用途 |
| --- | --- | --- |
| 啟動 | `sudo systemctl start iperf3.service` | 讓伺服器開始接受測試。 |
| 停止 | `sudo systemctl stop iperf3.service` | 停止目前的服務，不更改開機設定。 |
| 查看狀態 | `systemctl status --no-pager iperf3.service` | 確認服務是否正在執行。 |
| 查看日誌 | `sudo journalctl -u iperf3.service -n 50 --no-pager` | 查看最近 50 筆服務日誌。 |

## 常見問題

**客戶端連不到伺服器？** 先確認 `TARGET` 及 `PORT` 指向正確的主機和埠。在伺服器執行 `ss -ltn 'sport = :5201'`，確認有程式監聽 TCP 5201；如果使用常駐服務，再看服務狀態與日誌。

**防火牆要開哪個埠？** TCP 測試和 UDP 測試的控制連線都需要 `5201/tcp`。做 UDP 測試時還要允許 `5201/udp`。在主機防火牆及雲端網路安全規則中，只允許預定執行測試的客戶端連入。

**遇到權限錯誤？** 安裝套件或變更 systemd 服務要用 `sudo`。執行 `run.sh` 或直接監聽預設的 `5201` 不需要 root 權限；自訂伺服器埠時，優先選 `1024` 以上的埠。
