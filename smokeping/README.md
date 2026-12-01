# smokeping

## 一句話

用 SmokePing 持續量測網路延遲與掉包，並在網頁上查看變化。

## 什麼時候用

- 想找出延遲或掉包是否集中在特定時段。
- 想比較同一個目標的 ICMP 與 TCP 延遲。
- 想確認網路調整前後，延遲是否更穩定。

## 30 秒上手

在已安裝 Docker 與 Compose 的伺服器，先把 [`config/Targets`](config/Targets) 的 `host` 換成可達的量測目標。從儲存庫根目錄執行下列指令；把 `SERVER` 換成瀏覽器可連到的伺服器 IP，`HOST_PORT` 換成未使用的埠。

```bash
SERVER=203.0.113.10
HOST_PORT=8080
sudo HOST_PORT="$HOST_PORT" docker compose -f smokeping/compose.yaml up -d &&
curl -fsS -o /dev/null -w '%{http_code}\n' "http://$SERVER:$HOST_PORT/smokeping/smokeping.cgi"
```

第一條指令啟動容器，缺少映像時會連網下載。啟動指令成功後，`curl` 會確認網頁能否開啟；若服務還在初始化，稍候再查一次。收到 `200` 後，在瀏覽器開啟同一個網址，等幾輪取樣再查看圖表。

## 常用範例

以下指令都在伺服器的儲存庫根目錄執行。

| 我想… | 指令 | 白話說明 |
| --- | --- | --- |
| 量測 ICMP 延遲 | `sudoedit smokeping/config/Targets` | 把 `ICMPHost` 的 `host` 改成允許 ICMP echo 的目標位址。 |
| 比較 ICMP 和 TCP | `sudoedit smokeping/config/Targets` | 把 `ICMPHost` 和 `TCPHost` 指向同一個目標，並把 `TCPHost` 的 `port` 設為有服務在聽的埠。 |
| 套用量測設定 | `sudo docker compose -f smokeping/compose.yaml restart` | 重啟現有容器，讓 SmokePing 重新讀取設定。 |
| 查詢容器日誌 | `sudo docker compose -f smokeping/compose.yaml logs --tail=50` | 查看最近 50 筆訊息，找出設定或探測錯誤。 |

## 看懂輸出

網頁圖表的讀值示意：

```text
範圍       目標             中位延遲   掉包
最近 1 小時  203.0.113.20     18 ms      0%
```

`範圍` 是圖表涵蓋的時間，`目標` 是探測位址。先看 `掉包`：`0%` 表示這段時間發出的探測都有收到回應。`中位延遲` 是收到回應的往返時間中位數，單位是毫秒。

## 安裝方式

| 方式 | 指令與用途 |
| --- | --- |
| Ubuntu 直接安裝 | 在伺服器的儲存庫根目錄執行 `sudo ./install.sh smokeping`，安裝 Docker 與 Compose；要啟動常駐服務，見[常駐服務](#常駐服務)。 |
| 遠端安裝 | 新版安裝器發布後，在 Bash 執行 `(set -o pipefail; curl -fsSL https://raw.githubusercontent.com/pichuang/azure-network-measurement/main/install.sh \| sudo bash -s -- smokeping)`，把檔案放到 `/opt/azure-network-measurement` 並安裝 SmokePing。 |
| Docker | 在伺服器的儲存庫根目錄執行 `sudo docker compose -f smokeping/compose.yaml up -d`，用上游映像啟動服務。設定量測目標及連接埠的步驟見[上手指令](#30-秒上手)。 |
| 離線安裝 | 在有網路且裝有 Compose 的打包機，把上游映像與套件收進離線包；在相同 Ubuntu 版本及架構的伺服器解開安裝，指令見下方。 |

Ubuntu 22.04 與 24.04 使用官方 `universe` 的 `docker.io` 和 `docker-compose-v2`。請啟用 `*-updates`；使用 Ubuntu 套件庫可直接沿用根安裝器的離線打包流程，不必另加 Docker 的 APT 來源或 GPG 金鑰。

要固定遠端版本或先檢查再執行，見[遠端安裝說明](../README.md#curl--bash-遠端安裝)；把工具名稱 `iperf3` 改為 `smokeping`。先檢查時也請查閱 `smokeping/install.sh`。遠端安裝會替換舊目錄，升級前先備份 `config/`、`data/` 和 `.env`。

離線打包：在可連網、裝有 Docker 或 Podman 及 Compose 的主機上，從未部署過的乾淨儲存庫根目錄執行。`arch` 可用 `amd64` 或 `arm64`；`ubuntu` 和 `arch` 都要與目標伺服器相同。打包指令會下載指定架構的固定版本映像和 APT 套件，將離線包存到 `dist/`。打包器會收錄整個工具資料夾，請勿從含有實際設定、密碼或量測資料的目錄打包。

```bash
ubuntu=24.04
arch=amd64
./install.sh bundle smokeping --ubuntu "$ubuntu" --arch "$arch"
```

離線安裝：把 `dist/` 中產生的離線包複製到伺服器，從放置離線包的資料夾執行。若選了不同版本或架構，請改用實際檔名。安裝器會從 `image.tar` 載入映像；若沒有執行 systemd，請在 Docker 啟動後執行 `sudo docker image load --input smokeping/image.tar` 手動載入。

```bash
archive=anm-smokeping-ubuntu24.04-amd64.tar.gz
mkdir -p anm-smokeping-offline &&
tar -xzf "$archive" -C anm-smokeping-offline &&
cd anm-smokeping-offline &&
sudo ./install.sh smokeping --offline
```

已查證固定標籤提供 `linux/amd64` 和 `linux/arm64`。未驗證 systemd 主機上的開機自動啟動和告警郵件投遞。

## 常駐服務

在伺服器上，保留安裝時的儲存庫或解包目錄，不要搬移；由 root 啟動服務時，該目錄應只允許信任的管理者寫入。預設使用主機的 `80/tcp`。要改埠，在 `smokeping/.env` 設定 `HOST_PORT=8080`。

線上主機先安裝工具，再執行 `sudo docker compose -f smokeping/compose.yaml pull` 下載映像，最後執行 `sudo ./install.sh smokeping --service`。離線主機改用 `sudo ./install.sh smokeping --offline --service`。服務安裝後會立即啟動，也會設定開機自動啟動；systemd 啟動時不會下載映像。

若不交由 systemd 管理，可直接使用 Compose 欄的指令。兩種方式擇一，不要同時管理同一個容器。

| 動作 | systemd | Docker Compose | 白話說明 |
| --- | --- | --- | --- |
| 啟動 | `sudo systemctl start smokeping.service` | `sudo docker compose -f smokeping/compose.yaml up -d` | 讓網頁和探測開始運作。 |
| 停止 | `sudo systemctl stop smokeping.service` | `sudo docker compose -f smokeping/compose.yaml down` | 停止容器，但保留 `data/` 的量測資料。 |
| 查看狀態 | `systemctl status --no-pager smokeping.service` | `sudo docker compose -f smokeping/compose.yaml ps` | systemd 顯示啟動指令是否成功；要確認容器目前仍在跑，請看 Compose 的 `STATUS`。 |
| 查看日誌 | `sudo journalctl -u smokeping.service -n 50 --no-pager` | `sudo docker compose -f smokeping/compose.yaml logs --tail=50` | 分別查看服務啟停訊息和容器內的探測訊息。 |

## 常見問題

**網頁連不上？** 先用 `sudo docker compose -f smokeping/compose.yaml ps` 確認容器已啟動，再檢查網址的埠與路徑 `/smokeping/smokeping.cgi`。若日誌指出找不到映像，線上先執行 `pull`，離線先載入離線包內的映像。

**Docker 權限不足？** 用 `sudo` 執行 Docker 指令。`docker` 群組可取得等同 root 的權限，安裝器不會自行把帳號加進去。

**防火牆要允許什麼？** 只允許預定使用者連入主機的 `HOST_PORT/tcp`；若與 ifconfig.io 同機，請用不同埠。探測另需允許容器到目標的 ICMP 或指定 TCP 埠。

**如何啟用郵件告警？** 先在 `config/General`、`config/Alerts` 和 `config/ssmtp.conf` 填入部署環境的收寄件資訊；把 `cgiurl` 改成使用者可開啟的網址。帳密只放在部署端，不要提交，也不要包進離線包。
