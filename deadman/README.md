# deadman

## 一句話

用 [upa/deadman](https://github.com/upa/deadman) 在終端即時查看多個目標的 ICMP 或 TCP 回應、往返時間與掉包。

## 什麼時候用

- 想在網路變更前後，同時觀察多個閘道、主機或服務埠是否仍有回應。
- 想比較內部與 Azure 目標的往返時間，找出哪些目標一起出現異常。
- 想把每個目標的探測結果留存，事後比對掉包發生的時段。

## 30 秒上手

在測試來源主機[安裝 deadman](#安裝方式)，並開啟支援 curses 的互動式終端。在儲存庫根目錄複製範例設定；已有同名檔案時，`cp -i` 會先詢問是否覆寫。

```bash
CONFIG=./deadman-local.conf
cp -i deadman/azure.conf "$CONFIG"
```

開啟 `deadman-local.conf`，移除不用的探測列，把位址換成獲准量測的目標。存檔後執行下列指令。範例含 TCP 探測，需使用 `sudo`。

```bash
CONFIG=./deadman-local.conf
sudo CONFIG="$CONFIG" ./deadman/run.sh
```

畫面的 `SNT` 會持續增加，先看 `LOSS` 和 `RESULT`。按 `Ctrl+C` 停止。

## 常用範例

| 我想… | 指令 | 白話說明 |
| --- | --- | --- |
| 只用 ICMP 探測 | `CONFIG=./deadman-local.conf ./deadman/run.sh` | 先從設定檔移除 TCP 列，再從來源主機持續送出 ICMP 探測，通常不需 `sudo`。 |
| 同時追蹤多個 ICMP 或 TCP 目標 | `sudo CONFIG=./deadman-local.conf ASYNC=1 ./deadman/run.sh` | 啟用上游非同步模式，讓較慢的 ICMP 探測不必阻塞其他 ICMP 目標。 |
| 保存量測記錄 | `sudo CONFIG=./deadman-local.conf LOG_DIR=./deadman-logs ./deadman/run.sh` | 在指定資料夾以目標名稱分檔記錄時間、最新與平均往返時間，以及探測次數。 |
| 調整圖表和箭頭 | `sudo CONFIG=./deadman-local.conf SCALE=20 ASYNC=1 BLINK_ARROW=1 ./deadman/run.sh` | 讓圖表每格代表 20 毫秒，並在非同步模式下顯示閃爍的探測箭頭。 |
| 查詢參數 | `./deadman/run.sh --help` | 查看 `CONFIG`、圖表刻度 `SCALE`、非同步參數與記錄資料夾的用法。 |

### 設定檔欄位

[`azure.conf`](azure.conf) 每列用空白分隔；`CONFIG` 未設定時會讀取這個檔案。

| 設定欄位 | 怎麼填 |
| --- | --- |
| 第 1 欄：名稱 | 在畫面和記錄中辨識目標，例如 `vm-icmp`。每個目標用不同名稱。 |
| 第 2 欄：位址 | 填入探測目的地，例如 `10.0.0.20`。請換成你獲准量測的位址。 |
| 第 3 欄：`tcp=dstport:<port>` | 可省略。省略時使用 ICMP；例如 `tcp=dstport:53` 會用 `hping3` 探測 TCP 53，不會送出 DNS 查詢。 |
| `#` 和 `---` | `#` 開頭的整列是註解，`---` 是畫面上的分隔列。 |

只想看 DNS 主機是否有 TCP 回應時，保留設定檔內 `*-dns-tcp-53` 的列。其他上游欄位（例如指定來源介面的 `source` 或中繼的 `relay`）見[上游設定範例](https://github.com/upa/deadman/blob/4746fd6aae3625b44e19cb3cac566e0544c04dc9/deadman.conf)。

## 看懂輸出

下列是終端畫面的節錄；數字是示意值。

```text
HOSTNAME        ADDRESS         LOSS  RTT  AVG  SNT  RESULT
vm-icmp         10.0.0.20         0%    2    3   10  ▁▁▁▁
tcp-443         10.0.0.20        20%   12   11   10  ▂X▂X
```

| 欄位 | 怎麼看 |
| --- | --- |
| `HOSTNAME`／`ADDRESS` | 設定檔中的目標名稱和位址。 |
| `LOSS` | 探測失敗比例；先看這欄判斷是否持續掉包。 |
| `RTT`／`AVG` | 最新與平均的往返時間，單位是毫秒。 |
| `SNT` | 已送出的探測次數。 |
| `RESULT` | 近期探測紀錄：長條越高表示往返時間越長；`X` 表示探測失敗，例如逾時。`SCALE` 預設每格 10 毫秒。 |

## 安裝方式

在發起量測的主機安裝。Ubuntu 安裝支援 22.04 與 24.04。

| 方式 | 指令與用途 |
| --- | --- |
| Ubuntu 直接安裝 | 在儲存庫根目錄執行 `sudo ./install.sh deadman`。固定版本的原始碼在 `/opt/anm-deadman`，執行入口是 `/usr/local/bin/deadman`。 |
| 遠端安裝 | 新版安裝器發布後，在 Bash 執行 `(set -o pipefail; curl -fsSL https://raw.githubusercontent.com/pichuang/azure-network-measurement/main/install.sh \| sudo bash -s -- deadman)`，把檔案放到 `/opt/azure-network-measurement` 並安裝 deadman。 |
| Docker | 映像發布後，在儲存庫根目錄執行 `docker run --rm -it --network host --cap-add NET_RAW -e CONFIG=/probe.conf -v "$PWD/deadman-local.conf:/probe.conf:ro" ghcr.io/pichuang/anm-deadman`，唯讀掛載你準備的設定檔並開始探測。使用 Podman 時改用 `podman run`，並保留 `--cap-add NET_RAW`。 |
| 離線安裝 | 在有網路且裝有 `curl`、`sha256sum` 及 Podman 或 Docker 的主機執行 `./install.sh bundle deadman --ubuntu 24.04`。選擇與目標相同的 Ubuntu 版本和架構；把 `dist/` 中產生的離線包複製到目標主機，解開後執行 `sudo ./install.sh deadman --offline`。安裝只讀取包內的原始碼與 APT 套件，不需 `pip`。 |

要固定遠端版本或先檢查再執行，見[遠端安裝說明](../README.md#curl--bash-遠端安裝)；把工具名稱 `iperf3` 改為 `deadman`。先檢查時也請查閱 `deadman/install.sh`。

## 常駐服務

不適用。deadman 預期在互動式終端顯示量測畫面，不提供 systemd 服務，也不監聽連接埠。

## 常見問題

**看不到畫面或出現終端錯誤？** 在支援 curses 的互動式終端重試。若畫面無法容納所有目標，放大終端視窗或縮減設定檔列數。

**TCP 探測出現權限錯誤？** `hping3` 需要 raw socket 權限。在受控主機使用 `sudo CONFIG=./deadman-local.conf ./deadman/run.sh`；只使用可信任的設定檔。

**ICMP 或 TCP 探測都沒回應？** 先確認位址和設定的目的埠，例如 `53/tcp`。檢查防火牆是否放行該埠或 ICMP，以及回程路徑是否可達。某些閘道或防火牆不回應 ICMP；若要確認 DNS 是否能正確解析，仍要另做 DNS 查詢。

**修改設定後要重啟嗎？** 可送 `SIGHUP` 給執行中的 deadman 重新載入。保留的目標不會清除既有的探測紀錄。
