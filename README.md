# Azure 網路量測工具

在 Azure 或其他 Linux 網路上，選一個工具量測延遲、吞吐量、路徑或掉包，不必整套安裝。

**支援平台：** 根安裝器支援 Ubuntu 22.04 和 24.04，接受 `amd64` 與 `arm64`；`ifconfig-io` 只接受 `amd64`。CI 在 `amd64` 驗證兩版 Ubuntu 上的 8 個命令列工具，包括離線安裝。發布流程為這 8 個工具建置 `linux/amd64` 和 `linux/arm64` 映像；SmokePing 和 ifconfig.io 改用各自的 Compose 設定和上游映像。

**發布狀態：** 目前公開的 `main` 尚未包含新版安裝器，GHCR 範例也須等映像發布。已有重構分支的本機副本時，直接在該資料夾操作，略過下方的 `git clone` 和 `cd`。

## 我想量什麼 → 用哪個工具

表中的 IP 是範例，請換成你獲准量測的位址。`./` 開頭的指令從儲存庫根目錄執行；先依工具文件安裝，並在需要時啟動伺服器。

| 我想知道… | 工具 | 一行指令範例 | 白話說明 |
| --- | --- | --- | --- |
| 來回要多久，掉包在哪個方向？ | [2ping](2ping/README.md) | `TARGET=203.0.113.10 ./2ping/run.sh ping` | 向測試伺服器送 5 次 UDP 探測，看延遲和掉包方向。 |
| TCP 在閒置或負載下延遲多少？ | [sockperf](sockperf/README.md) | `TARGET=203.0.113.10 ./sockperf/run.sh under-load` | 持續傳送 TCP 訊息，抽樣量測負載下的來回延遲。 |
| 兩台主機之間可以傳多快？ | [iperf3](iperf3/README.md) | `TARGET=203.0.113.10 ./iperf3/run.sh tcp` | 從客戶端送 10 秒 TCP 流量，查看接收端的平均速率。 |
| 封包走過哪些節點？ | [mtr](mtr/README.md) | `TARGET=203.0.113.10 ./mtr/run.sh report` | 送出 ICMP 探測，把各跳的回應和掉包統計存成報告。 |
| 這個公有 IP 由哪個網路公告？ | [asn](asn/README.md) | `TARGET=203.0.113.10 ./asn/run.sh lookup` | 向上游查詢網段、公告來源和 RPKI 驗證；請換成獲准對外查詢的公有 IP。 |
| 哪些目標現在開始掉包？ | [deadman](deadman/README.md) | `sudo CONFIG=./deadman-local.conf ./deadman/run.sh` | 讀取預先準備的設定檔，在同一個終端監看多個 ICMP 或 TCP 目標。 |
| 延遲或掉包常在哪個時段發生？ | [SmokePing](smokeping/README.md) | `sudo HOST_PORT=8080 docker compose -f smokeping/compose.yaml up -d` | 在伺服器開始持續取樣，之後可從網頁看趨勢；先設定量測目標。 |
| 伺服器看到我的對外 IP 是什麼？ | [ifconfig.io](ifconfig-io/README.md) | `curl -fsS http://203.0.113.10:8081/ip` | 向自己的 ifconfig.io 伺服器查詢，印出它看到的來源 IP。 |
| 網路變慢時，程式會怎麼反應？ | [tc](tc/README.md) | `sudo DEV=lo LATENCY=100ms ./tc/run.sh delay` | 在隔離測試機上為本機迴路增加 100 毫秒延遲；測完用 `sudo DEV=lo ./tc/run.sh clear` 復原。 |
| 探測有抵達目標嗎？ | [probe-target](probe-target/README.md) | `sudo SOURCE_IP=198.51.100.27 IPWATCH_IFACE=eth0 IPWATCH_HOST=10.0.0.12 ./probe-target/run.sh watch` | 在目標主機上，查看指定來源的探測是否抵達、主機有沒有送出回應。 |

## 30 秒快速開始

在有 Git、可使用 `sudo` 的 Ubuntu 主機上，先用 mtr 跑一次路徑量測。不用準備另一台伺服器。把 `203.0.113.10` 換成可達的測試目標；文件保留位址本身不會在公網回應。

```bash
git clone https://github.com/pichuang/azure-network-measurement.git &&
cd azure-network-measurement &&
sudo ./install.sh mtr &&
TARGET=203.0.113.10 COUNT=5 ./mtr/run.sh report
```

前兩行下載並進入儲存庫，第三行安裝 mtr，最後一行送出 5 輪 ICMP 探測。看到 `已儲存報告` 後，開啟它列出的 `./report/` 檔案，先看最後一跳的 `Loss%`（未收到回覆的比例）和 `Avg`（平均來回時間，毫秒）。

若看到封包權限錯誤，見 [mtr 常見問題](mtr/README.md#常見問題)。在 Podman 容器內執行時，啟動容器需加 `--cap-add NET_RAW`。

## 四種安裝方式

### Ubuntu 直接安裝

已有儲存庫時，在根目錄執行。第一行安裝 iperf3，第二行顯示版本，確認指令可執行。

```bash
sudo ./install.sh iperf3 &&
iperf3 --version
```

要讓 iperf3 伺服器持續等候測試，改用 `sudo ./install.sh iperf3 --service`。只想用兩台主機測一次，見 [iperf3 上手指令](iperf3/README.md#30-秒上手)。

### `curl | bash` 遠端安裝

沒有儲存庫時，在 Bash 執行這段指令。`curl` 下載安裝器並交給有 root 權限的 Bash；`pipefail` 讓下載失敗時整段回報錯誤。安裝器會再下載同一版本的完整檔案，放到 `/opt/azure-network-measurement` 後安裝 iperf3。預設版本是 `main`；要固定版本，把 `ref` 換成已發布、可信任的 Git 標籤或完整 commit SHA。下載網址和 `ANM_REF` 都用同一個 `ref`。

```bash
(
  set -o pipefail
  ref=main
  curl -fsSL "https://raw.githubusercontent.com/pichuang/azure-network-measurement/$ref/install.sh" | sudo ANM_REF="$ref" bash -s -- iperf3
)
```

**安全提醒：** 管線會用 root 權限直接執行遠端程式，也可能替換既有的安裝目錄。先備份部署設定和資料。若要先檢查再執行，以下做法會下載完整封存檔，解開後讓你檢閱安裝器、共用函式及 iperf3 的安裝腳本。

```bash
ref=main
review_dir=$(mktemp -d) &&
curl -fsSL "https://github.com/pichuang/azure-network-measurement/archive/$ref.tar.gz" -o "$review_dir/anm.tar.gz" &&
tar -xzf "$review_dir/anm.tar.gz" -C "$review_dir" --strip-components=1 &&
cd "$review_dir" &&
less install.sh lib/common.sh iperf3/install.sh
```

確認內容可信任後，在同一個資料夾執行。這次用的是剛才檢查過的檔案，不會由安裝器重新下載整份儲存庫。

```bash
sudo ./install.sh iperf3
```

### Docker

映像發布後，在已有 Docker 的 Linux 客戶端執行。把位址換成已啟動的 iperf3 伺服器。容器使用主機網路量測 TCP 吞吐量，結束後自動移除容器。

```bash
docker run --rm --network host ghcr.io/pichuang/anm-iperf3 -c 203.0.113.10
```

其餘命令列映像用 `ghcr.io/pichuang/anm-<tool>`，各映像接受的參數請見工具文件。兩個網頁服務不用 GHCR 映像：在已有 Docker 與 Compose 的伺服器上，依 [SmokePing](smokeping/README.md#30-秒上手) 或 [ifconfig.io](ifconfig-io/README.md#30-秒上手) 的步驟設定後啟動。

### 離線包

**有網路的打包機：** 在裝有 Podman 或 Docker 的乾淨儲存庫根目錄執行。選擇與目標主機相同的 Ubuntu 版本和架構；下例會把 iperf3 與所需 APT 套件打包到 `dist/anm-iperf3-ubuntu24.04-amd64.tar.gz`。

```bash
./install.sh bundle iperf3 --ubuntu 24.04 --arch amd64
```

**沒網路的目標機：** 把上面的離線包複製到目前資料夾，然後解開並安裝。`--offline` 只用包內的檔案，不會連網下載。

```bash
mkdir -p anm-iperf3-offline &&
tar -xzf anm-iperf3-ubuntu24.04-amd64.tar.gz -C anm-iperf3-offline &&
cd anm-iperf3-offline &&
sudo ./install.sh iperf3 --offline
```

打包 SmokePing 或 ifconfig.io 另需 Compose，才會把上游映像收進離線包。不要從存有部署密碼、實際設定或量測資料的資料夾打包。

## install.sh 指令速查

在儲存庫根目錄執行 `./install.sh --help` 可看完整用法。

| 指令或參數 | 可複製範例 | 白話說明 |
| --- | --- | --- |
| `list` | `./install.sh list` | 列出可用工具與用途，不安裝。 |
| `<tool>` | `sudo ./install.sh iperf3` | 安裝指定的工具。 |
| `--service` | `sudo ./install.sh iperf3 --service` | 一併安裝工具提供的 systemd 常駐服務並嘗試啟動；沒有服務時會略過。需要先設定或下載映像的工具，請依個別文件操作。 |
| `--offline` | `sudo ./install.sh iperf3 --offline` | 從已解開的離線包安裝單一工具。可和 `--service` 一起用，不適用於 `all` 或遠端管線。 |
| `all [--service]` | `sudo ./install.sh all` | 依序安裝所有工具。`arm64` 遇到只支援 `amd64` 的 ifconfig.io 時會停止，請改裝個別工具。兩個網頁服務預設都用 `80/tcp`，啟動前要分開設定。 |
| `bundle <tool>` | `./install.sh bundle iperf3` | 為一個工具建立離線包，不在打包機上安裝該工具。 |
| `bundle --ubuntu` | `./install.sh bundle iperf3 --ubuntu 22.04` | 指定目標 Ubuntu 版本，可用 `22.04` 或 `24.04`，預設 `24.04`。 |
| `bundle --arch` | `./install.sh bundle iperf3 --arch arm64` | 指定目標架構，可用 `amd64` 或 `arm64`，預設 `amd64`，仍受工具的架構限制。 |
| `bundle --out` | `./install.sh bundle iperf3 --out ./dist` | 指定離線包的輸出資料夾，預設 `./dist/`。 |

## 工具一覽

| 工具 | 用途 |
| --- | --- |
| [2ping](2ping/README.md) | 透過 UDP 量測來回延遲，並判斷掉包方向。 |
| [asn](asn/README.md) | 查詢 IP 的自治系統、BGP 路由與 RPKI 驗證資訊。 |
| [deadman](deadman/README.md) | 即時觀察多個目標的 ICMP 或 TCP 回應與掉包。 |
| [ifconfig-io](ifconfig-io/README.md) | 從 HTTP 回應查詢客戶端對外的來源 IP 位址。 |
| [iperf3](iperf3/README.md) | 量測兩台主機之間的 TCP 或 UDP 吞吐量。 |
| [mtr](mtr/README.md) | 逐跳量測網路路徑的延遲、掉包與抖動。 |
| [probe-target](probe-target/README.md) | 在目標主機查看探測封包、常駐記錄與彙整報表。 |
| [smokeping](smokeping/README.md) | 持續量測網路延遲與掉包，並在網頁顯示趨勢。 |
| [sockperf](sockperf/README.md) | 量測 TCP 來回延遲、負載下延遲與吞吐量。 |
| [tc](tc/README.md) | 為指定介面的送出流量模擬延遲、掉包、損毀或重複。 |

## Azure 量測注意事項

**要比較兩台 Azure 主機之間的延遲，優先用 2ping（UDP）或 sockperf（TCP）。** Azure 環境中的 ICMP 回應可能被限速、過濾，或走不同的處理流程。因此，`ping`、`fping`、`traceroute`、mtr 和 deadman 的 ICMP 延遲或掉包數字，適合當排查線索，不宜直接當成應用程式的表現。量測前確認 Azure 網路安全規則與主機防火牆都允許測試用的協定及連接埠。

| 想確認的事 | 建議與原因 |
| --- | --- |
| 端到端延遲 | 用 2ping 或 sockperf，選接近實際流量的協定；它們量的是探測訊息的來回時間，不含實際應用程式的處理時間。 |
| 吞吐量 | 用 iperf3 量 TCP 或 UDP。若要看 TCP 訊息的傳送速率，也可用 sockperf 的 `throughput` 模式。 |
| 能否連到目標 | `ping`、`fping` 或 deadman 有回應，只表示該種探測可達。要確認某個服務，改測它實際使用的協定和埠；沒回應時可用 probe-target 確認封包是否抵達。 |
| 路徑或路由 | 用 `traceroute` 或 mtr 看逐跳回應；只有中間一跳沒回應，不代表它沒轉送封包。asn 可查公有網段的路由公告，不是延遲測試。 |
