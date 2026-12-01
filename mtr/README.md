# mtr

## 一句話

用 mtr 逐跳量測網路路徑的延遲、掉包與抖動，找出異常從哪一跳開始。

## 什麼時候用

- 想找出往目標的路徑中，延遲或掉包從哪一跳開始。
- 想留下有時間戳的報告，比較尖峰與離峰的網路品質。
- 想在 ICMP 遭阻擋時，改用 TCP 探測應用程式的連接埠。

## 30 秒上手

在量測來源主機[安裝 mtr](#安裝方式)，從儲存庫根目錄執行。把 `TARGET` 換成你可量測的目標。

```bash
TARGET=203.0.113.10
COUNT=5
TARGET="$TARGET" COUNT="$COUNT" ./mtr/run.sh report
```

探測結束後，開啟指令顯示的 `./report/` 檔案路徑，先看最後一跳的 `Loss%` 和 `Avg`。`./report/` 位於執行指令時的工作資料夾。

## 常用範例

以下指令都在量測來源主機的儲存庫根目錄執行。把範例位址換成你的目標。

| 我想… | 指令 | 白話說明 |
| --- | --- | --- |
| 即時觀察路徑 | `TARGET=203.0.113.10 ./mtr/run.sh interactive` | 持續送出 ICMP 探測，在畫面更新每一跳的統計；按 `q` 結束。 |
| 儲存包含 100 輪探測的 ICMP 報告 | `TARGET=203.0.113.10 COUNT=100 ./mtr/run.sh report` | 把結果寫入 `report/mtr-<target>-<timestamp>.txt`；時間戳使用 UTC。 |
| 用 TCP 探測服務的連接埠 | `TARGET=203.0.113.10 TCP_PORT=443 COUNT=10 ./mtr/run.sh tcp` | 對 `443/tcp` 送出 10 輪 SYN 探測，把含目的埠和時間戳的報告存到 `./report/`。這不會檢查應用程式內容。 |
| 查預設值 | `./mtr/run.sh --help` | 顯示模式與環境變數；兩種報告預設探測 10 輪，TCP 預設目的埠為 `443`。 |

## 看懂輸出

下列是寬版文字報告的節錄，數字為示意值。報告顯示 IP 位址，不做反向 DNS 查詢。

```text
HOST: probe            Loss%  Snt Drop  Rcv    Last  Best   Avg  Wrst   StDev Gmean   Jttr Javg Jmax Jint
  1.|-- 192.0.2.1        0.0%    5    0    5     1.0   0.9   1.0   1.2     0.1   1.0    0.1  0.1  0.2  0.1
  2.|-- 203.0.113.10    20.0%    5    1    4    11.0  10.1  10.8  11.3     0.5  10.8    0.3  0.4  0.9  0.2
```

| 欄位 | 怎麼看 |
| --- | --- |
| `HOST` | 報告開頭是量測來源；每個編號列出探測路徑上的一跳。 |
| `Loss%`／`Snt`／`Drop`／`Rcv` | 掉包比例／送出數／未收到回應的封包數／收到回應數。先看最後一跳。 |
| `Last`／`Best`／`Avg`／`Wrst` | 最新、最低、平均與最高的往返時間，單位是毫秒。用 `Avg` 比較整段量測的延遲。 |
| `StDev`／`Gmean` | 往返時間的標準差與幾何平均，單位是毫秒。 |
| `Jttr`／`Javg`／`Jmax`／`Jint` | 當前、平均、最大與封包到達間隔的抖動估計，單位是毫秒。 |

如果只有中間一跳顯示掉包、後面各跳卻沒有，常見原因是該設備限制探測回應，而非轉送封包時掉包。

## 安裝方式

在發起量測的主機安裝。Ubuntu 安裝支援 22.04 與 24.04。

| 方式 | 指令與用途 |
| --- | --- |
| Ubuntu 直接安裝 | 在儲存庫根目錄執行 `sudo ./install.sh mtr`，安裝提供 mtr 指令的 `mtr-tiny` 套件。 |
| 遠端安裝 | 新版安裝器發布後，在 Bash 執行 `(set -o pipefail; curl -fsSL https://raw.githubusercontent.com/pichuang/azure-network-measurement/main/install.sh \| sudo bash -s -- mtr)`，把檔案放到 `/opt/azure-network-measurement` 並安裝 mtr。 |
| Docker | 映像發布後，在量測來源執行 `docker run --rm -it --network host -e TARGET=203.0.113.10 ghcr.io/pichuang/anm-mtr interactive`，即時查看每一跳的統計。需要 `NET_RAW`（Docker 預設提供）；Podman 使用 `podman run --rm -it --network host --cap-add NET_RAW -e TARGET=203.0.113.10 ghcr.io/pichuang/anm-mtr interactive`。 |
| 離線安裝 | 在有網路且裝有 Podman 或 Docker 的主機執行 `./install.sh bundle mtr --ubuntu 24.04`。選擇與目標相同的 Ubuntu 版本和架構；把 `dist/` 中產生的離線包複製到目標主機，解開後執行 `sudo ./install.sh mtr --offline`。 |

要固定遠端版本或先檢查再執行，見[遠端安裝說明](../README.md#curl--bash-遠端安裝)；把工具名稱 `iperf3` 改為 `mtr`。先檢查時也請查閱 `mtr/install.sh`。

## 常駐服務

不適用。mtr 從來源主機發起量測，不需要在來源或目的端啟動 mtr 伺服器。

## 常見問題

**ICMP 報告全是掉包？** 有些網路會封鎖 ICMP 或限制回應頻率。先確認來源與目標之間的防火牆是否允許 ICMP，再用 `tcp` 模式比對已允許的服務埠。TCP 模式仍可能收不到中間設備回傳的 ICMP 超時訊息。

**TCP 探測收不到最後一跳？** 確認 `TCP_PORT` 是目標服務的埠，並檢查主機防火牆及雲端網路安全規則是否允許從量測來源連入該 `tcp` 埠，例如 `443/tcp`。

**收到 raw socket 或權限錯誤？** ICMP 和 TCP 探測都需要開啟 raw socket 的權限。確認安裝的 `mtr-packet` 保留套件設定的權限；在受控主機可重試 `sudo TARGET=203.0.113.10 ./mtr/run.sh report`。容器需要 `NET_RAW`：Docker 預設提供此權限，Podman 或移除了此權限的 Docker 設定需加 `--cap-add NET_RAW`。
