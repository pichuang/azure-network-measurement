# sockperf

## 一句話

用 sockperf 量測兩台主機之間的 TCP 來回延遲、負載下延遲與吞吐量。

## 什麼時候用

- 想比較兩條路徑的平均和尾端來回延遲。
- 想知道持續送出訊息時，來回延遲會不會上升。
- 想量測客戶端向伺服器持續傳送 TCP 訊息的速度。

## 30 秒上手

先在兩台主機安裝 sockperf（見[安裝方式](#安裝方式)），並允許客戶端連到伺服器的 `11111/tcp`。

在伺服器執行下列指令，測完可按 `Ctrl+C` 停止。已啟用常駐服務時，略過這一步。

```bash
sockperf server --tcp --port 11111
```

在客戶端的 repo 根目錄執行下列指令。把 `TARGET` 換成伺服器位址。

```bash
TARGET=203.0.113.10 ./sockperf/run.sh ping-pong
```

預設量測 10 秒，每次收到回覆才送下一筆。結束後先看 `Summary: Round trip` 的平均來回延遲。

## 常用範例

以下指令都在客戶端的 repo 根目錄執行。

| 我想… | 指令 | 白話說明 |
| --- | --- | --- |
| 量測 1500 位元組訊息的來回延遲 | `TARGET=203.0.113.10 TIME=30 MSG_SIZE=1500 ./sockperf/run.sh ping-pong` | 連續測 30 秒，每次收到伺服器回覆才送下一筆。 |
| 看持續傳送時的延遲 | `TARGET=203.0.113.10 TIME=20 MPS=5000 ./sockperf/run.sh under-load` | 以每秒 5000 筆的目標速率傳送 20 秒，每 100 筆抽樣量測一次來回延遲。 |
| 看客戶端的傳送速率 | `TARGET=203.0.113.10 MSG_SIZE=1500 ./sockperf/run.sh throughput` | 以最大速率向伺服器傳送 10 秒，不等待逐筆回覆。 |
| 查詢可調參數 | `./sockperf/run.sh --help` | 顯示各模式與環境變數的預設值，不會開始量測。 |

## 看懂輸出

下列是 `ping-pong` 的摘要範例；數字是示意值。

```text
sockperf: [Valid Duration] RunTime=9.550 sec; SentMessages=160300; ReceivedMessages=160300
sockperf: # dropped messages = 0; # duplicated messages = 0; # out-of-order messages = 0
sockperf: Summary: Round trip is 57.265 usec
sockperf: ---> percentile 99.000 =  136.914
```

| 欄位 | 怎麼看 |
| --- | --- |
| `RunTime` | 計入統計的秒數，不含暖機等未採樣時間。 |
| `SentMessages`／`ReceivedMessages` | 計入統計的送出訊息數與收到的回覆數。 |
| `dropped`／`duplicated`／`out-of-order messages` | 未收到、重複收到、未依順序收到的回覆數，不是 TCP 封包的掉包數。 |
| `Summary: Round trip` | 先看平均來回延遲，`usec` 是微秒。 |
| `percentile 99.000` | 第 99 百分位的來回延遲，範例約有 99% 的樣本不超過 136.914 微秒。 |

`throughput` 模式不量測來回延遲，改看 `BandWidth` 的客戶端傳送速率。

## 安裝方式

Ubuntu 直接安裝與遠端安裝支援 22.04 和 24.04，兩端都需要安裝。APT 套件位於 `universe`。

| 方式 | 指令與用途 |
| --- | --- |
| Ubuntu 直接安裝 | 在 repo 根目錄執行 `sudo ./install.sh sockperf`；伺服器要安裝並啟動常駐服務時，改用 `sudo ./install.sh sockperf --service`。 |
| 遠端安裝 | 執行 `curl -fsSL https://raw.githubusercontent.com/pichuang/azure-network-measurement/main/install.sh \| sudo bash -s -- sockperf`，把 repo 安裝檔放到 `/opt/azure-network-measurement` 並安裝 sockperf。 |
| Docker | 預期可用 `docker run --rm -it --network host ghcr.io/pichuang/anm-sockperf ping-pong --tcp --ip 203.0.113.10 --full-rtt`，從容器測已啟動的伺服器。映像在 M3 發布，尚未可用。 |
| 離線安裝 | 在有網路且裝有 Podman 或 Docker 的主機執行 `./install.sh bundle sockperf --ubuntu 24.04 --arch amd64`，把 `dist/anm-sockperf-ubuntu24.04-amd64.tar.gz` 複製到目標主機的目前資料夾，再執行 `mkdir -p anm-sockperf-offline && tar -xzf anm-sockperf-ubuntu24.04-amd64.tar.gz -C anm-sockperf-offline && cd anm-sockperf-offline && sudo ./install.sh sockperf --offline`。打包時請選與目標相同的 Ubuntu 版本和架構。 |

遠端安裝若要固定版本，把以下的 `ref` 換成要使用的 Git 標籤，讓腳本與 repo 封存檔使用同一個版本。

```bash
ref=main
curl -fsSL "https://raw.githubusercontent.com/pichuang/azure-network-measurement/$ref/install.sh" | sudo ANM_REF="$ref" bash -s -- sockperf
```

## 常駐服務

在伺服器的 repo 根目錄執行 `sudo ./install.sh sockperf --service`，會安裝 `sockperf.service`、立即啟動並設定開機自動啟動。離線包可用 `sudo ./install.sh sockperf --offline --service`。服務監聽 `11111/tcp`。

| 動作 | 指令 | 用途 |
| --- | --- | --- |
| 啟動 | `sudo systemctl start sockperf.service` | 讓伺服器開始接受測試。 |
| 停止 | `sudo systemctl stop sockperf.service` | 停止目前的服務，不更改開機設定。 |
| 查看狀態 | `systemctl status --no-pager sockperf.service` | 確認服務是否正在執行。 |
| 查看日誌 | `sudo journalctl -u sockperf.service -n 50 --no-pager` | 查看最近 50 筆服務日誌。 |

## 常見問題

**客戶端連不到伺服器？** 確認 `TARGET` 和 `PORT` 指向正確的伺服器。在伺服器執行 `ss -ltn 'sport = :11111'` 檢查是否正在監聽；若手動啟動伺服器，確認有加 `--tcp`，否則會使用 UDP。

**防火牆要開哪個埠？** 若使用 UFW，在伺服器執行 `sudo ufw status verbose`，確認允許測試客戶端連入 `11111/tcp`，並檢查雲端網路安全規則。這裡的 TCP 測試不需開 `11111/udp`。

**遇到權限錯誤？** 用 `id -u` 查目前是否為 root（輸出 `0`），安裝套件或變更 systemd 服務時請用 `sudo`。執行 `run.sh` 或直接監聽 `11111/tcp` 不需要 root 權限；自訂監聽埠時，優先選 `1024` 以上的埠。
