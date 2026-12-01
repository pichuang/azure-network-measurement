# tc

## 一句話

用 `tc netem` 在指定的 Linux 介面模擬送出封包的延遲、掉包、損毀或重複。

## 什麼時候用

- 想確認應用程式在高延遲或延遲起伏的網路下，是否會逾時。
- 想觀察掉包、封包內容損毀或重複時，應用程式如何重試或處理。

> [!WARNING]
> 規則會影響整台主機經該介面送出的流量，而非只影響單一程式。請用隔離測試環境及本機主控台，**不要在遠端 SSH 使用的介面上設定**。

## 30 秒上手

在隔離的 Linux 測試主機[安裝 tc](#安裝方式)，從儲存庫根目錄執行。以下只對測試主機的本機迴路介面 `lo` 加入 100 毫秒延遲，確認後立即復原。

```bash
DEV=lo
LATENCY=100ms
sudo DEV="$DEV" LATENCY="$LATENCY" ./tc/run.sh delay
sudo DEV="$DEV" ./tc/run.sh show
sudo DEV="$DEV" ./tc/run.sh clear
sudo DEV="$DEV" ./tc/run.sh show
```

第一次 `show` 會列出 `netem` 和 `delay`；第二次不應再看到本腳本加入的 `netem` 規則。

## 常用範例

`DEV` 預設是 `eth0`，不會自動偵測。下表使用隔離測試環境的 `lo`；更換介面時，加入規則與復原須使用相同的 `DEV`。

| 我想… | 指令 | 白話說明 |
| --- | --- | --- |
| 增加延遲 | `sudo DEV=lo LATENCY=100ms ./tc/run.sh delay` | 封包約晚 100 毫秒送出；用 `sudo DEV=lo ./tc/run.sh clear` 復原。 |
| 增加延遲並讓它起伏 | `sudo DEV=lo LATENCY=100ms JITTER=10ms CORRELATION=10% ./tc/run.sh delay` | 延遲以 100 毫秒為基準，加入 10 毫秒變動量及 10% 關聯比例；用 `sudo DEV=lo ./tc/run.sh clear` 復原。 |
| 模擬掉包 | `sudo DEV=lo LOSS=0.1% ./tc/run.sh loss` | 隨機丟棄約 0.1% 的送出封包，可加 `CORRELATION=10%` 模擬連續掉包；用 `sudo DEV=lo ./tc/run.sh clear` 復原。 |
| 模擬封包損毀 | `sudo DEV=lo CORRUPT=0.1% ./tc/run.sh corrupt` | 隨機改動約 0.1% 的送出封包內容；用 `sudo DEV=lo ./tc/run.sh clear` 復原。 |
| 模擬重複封包 | `sudo DEV=lo DUPLICATE=1% ./tc/run.sh duplicate` | 約 1% 的送出封包會多送一份；用 `sudo DEV=lo ./tc/run.sh clear` 復原。 |
| 查看或清除規則 | `sudo DEV=lo ./tc/run.sh show`／`sudo DEV=lo ./tc/run.sh clear` | `show` 不變更設定；`clear` 只移除本工具加入的 `netem` 根規則，完成後可再執行 `show` 確認。 |
| 查詢可調參數 | `./tc/run.sh --help` | 顯示模式與環境變數的預設值，不更動任何網路規則。 |

## 看懂輸出

下列是 `show` 看見延遲規則的示意輸出：

```text
執行： tc qdisc show dev lo
qdisc netem a11: root refcnt 2 limit 1000 delay 100ms
```

| 欄位 | 怎麼看 |
| --- | --- |
| `執行` | 腳本即將執行的 `tc` 指令；先確認 `dev` 後的介面名稱。 |
| `qdisc netem`／`a11:`／`root` | 介面以 `netem` 排程送出封包。`a11:` 是本腳本使用的識別碼，`root` 表示規則位於介面的根排程。 |
| `refcnt`／`limit` | 核心引用次數／排程佇列最多可容納的封包數。 |
| `delay` | 規則設定的延遲；此處是 100 毫秒。其他模式會列出掉包、損毀或重複比例。 |

## 安裝方式

在要模擬網路異常的 Linux 測試主機安裝。Ubuntu 安裝支援 22.04 與 24.04。

| 方式 | 指令與用途 |
| --- | --- |
| Ubuntu 直接安裝 | 在儲存庫根目錄執行 `sudo ./install.sh tc`，安裝提供 tc 指令的 `iproute2` 套件。 |
| 遠端安裝 | 新版安裝器發布後，在 Bash 執行 `(set -o pipefail; curl -fsSL https://raw.githubusercontent.com/pichuang/azure-network-measurement/main/install.sh \| sudo bash -s -- tc)`，把檔案放到 `/opt/azure-network-measurement` 並安裝 tc。 |
| Docker | 映像發布後，在隔離的 Linux 主機執行 `docker run --rm --network host --cap-add NET_ADMIN -e DEV=lo ghcr.io/pichuang/anm-tc show`，查看主機 `lo` 的規則。使用 Podman 時改用 `sudo podman run`，並保留 `--network host` 與 `--cap-add NET_ADMIN`。變更規則會影響主機網路；只測容器自己的介面時，省略 `--network host`。 |
| 離線安裝 | 在有網路且裝有 Podman 或 Docker 的主機執行 `./install.sh bundle tc --ubuntu 24.04`。選擇與目標相同的 Ubuntu 版本和架構；把 `dist/` 中產生的離線包複製到目標主機，解開後執行 `sudo ./install.sh tc --offline`。 |

要固定遠端版本或先檢查再執行，見[遠端安裝說明](../README.md#curl--bash-遠端安裝)；把工具名稱 `iperf3` 改為 `tc`。先檢查時也請查閱 `tc/install.sh`。

## 常駐服務

不適用。`tc` 規則是暫態的核心設定，不需要常駐程式，重開機後即失效。

## 常見問題

**執行時顯示權限不足或不支援 `netem`？** 一律使用 `sudo`。在容器還需要 `NET_ADMIN`，且 Linux 主機核心必須支援 `sch_netem`。

**新增時顯示規則已存在？** 先用 `sudo DEV=lo ./tc/run.sh show` 檢查。若已有本工具的 `a11:` 規則，先 `clear` 再加入下一種效果。腳本不會覆寫或清除其他自訂的根規則。

**為什麼連線變慢、不只一個服務受影響？** `netem` 不依防火牆連接埠篩選流量，會作用於整個介面的送出方向。回到本機主控台，用同一介面執行 `clear`。
