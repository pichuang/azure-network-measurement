# ifconfig-io

## 一句話

用 ifconfig.io 查詢 HTTP 伺服器看到的客戶端來源 IP，確認流量從哪個位址離開網路。

## 什麼時候用

- 想確認客戶端經過 VPN 或 NAT 後，伺服器看到哪個來源 IP。
- 想比較同一台客戶端從不同網路連入時的出口位址。
- 想在自己的環境提供來源 IP 查詢，不依賴公開服務。

## 30 秒上手

在已安裝 Docker 與 Compose 的 amd64 伺服器，從儲存庫根目錄執行下列指令。把 `HOST_PORT` 改成未使用的埠。第一條指令只在缺少 `.env` 時建立設定；成功後，第二條以指定的主機埠啟動容器，缺少映像時會連網下載。

```bash
HOST_PORT=8081
(test -e ifconfig-io/.env || cp ifconfig-io/.env.example ifconfig-io/.env) &&
sudo HOST_PORT="$HOST_PORT" docker compose -f ifconfig-io/compose.yaml up -d
```

在要查詢出口位址的客戶端執行下列指令，把 `SERVER` 和 `HOST_PORT` 換成能從客戶端連到的伺服器 IP 和埠。

```bash
SERVER=203.0.113.10
HOST_PORT=8081
curl -fsS "http://$SERVER:$HOST_PORT/ip"
```

指令會印出伺服器看到的客戶端 IP。

## 常用範例

| 我想… | 指令 | 白話說明 |
| --- | --- | --- |
| 查詢出口 IP | `curl -fsS http://203.0.113.10:8081/ip` | 在客戶端執行，回傳服務看到的來源 IP。 |
| 確認容器監聽的埠 | `sudo docker compose -f ifconfig-io/compose.yaml ps` | 在伺服器的儲存庫根目錄查看容器狀態和主機埠。 |
| 設定服務網域 | `sudoedit ifconfig-io/.env` | 在伺服器的儲存庫根目錄修改 `HOSTNAME`，例如從 `ifconfig.example.com` 換成自己的網域。 |

`.env` 只用在本機部署，Git 會忽略它；重跑安裝也不會覆蓋。保留 `PORT=8080`，若要改主機對外的埠，請設 `HOST_PORT`。使用 Compose 時，重新執行[常駐服務](#常駐服務)中的 `up -d` 以套用設定；交由 systemd 管理時，用 `sudo systemctl restart ifconfig-io.service` 重建容器。

## 看懂輸出

`/ip` 的回應範例只有一欄：

```text
198.51.100.27
```

這一欄是 HTTP 伺服器看到的來源 IP。若客戶端經過 NAT，通常會看到轉換後的位址。若前方有反向代理，可能看到代理的位址；只應信任由受控代理設定的來源標頭。

## 安裝方式

| 方式 | 指令與用途 |
| --- | --- |
| Ubuntu 直接安裝 | 在 amd64 伺服器的儲存庫根目錄執行 `sudo ./install.sh ifconfig-io`，安裝 Docker、Compose 並準備 `.env`；要啟動常駐服務，見[常駐服務](#常駐服務)。 |
| 遠端安裝 | 新版安裝器發布後，在 Bash 執行 `(set -o pipefail; curl -fsSL https://raw.githubusercontent.com/pichuang/azure-network-measurement/main/install.sh \| sudo bash -s -- ifconfig-io)`，把檔案放到 `/opt/azure-network-measurement` 並安裝 ifconfig.io。 |
| Docker | 在 amd64 伺服器上依[上手指令](#30-秒上手)備妥 `.env`，再從儲存庫根目錄執行 `sudo docker compose -f ifconfig-io/compose.yaml up -d`，用上游映像啟動服務。 |
| 離線安裝 | 在有網路且裝有 Compose 的打包機，把上游映像與套件收進離線包；在相同 Ubuntu 版本的 amd64 伺服器解開安裝，指令見下方。 |

Ubuntu 22.04 與 24.04 使用官方 `universe` 的 `docker.io` 和 `docker-compose-v2`。請啟用 `*-updates`；使用 Ubuntu 套件庫可直接沿用根安裝器的離線打包流程，不必另加 Docker 的 APT 來源或 GPG 金鑰。

要固定遠端版本或先檢查再執行，見[遠端安裝說明](../README.md#curl--bash-遠端安裝)；把工具名稱 `iperf3` 改為 `ifconfig-io`。先檢查時也請查閱 `ifconfig-io/install.sh`。遠端安裝會替換舊目錄，升級前先備份 `.env`。

離線打包：在可連網、裝有 Docker 或 Podman 及 Compose 的主機上，從沒有 `.env` 的乾淨儲存庫根目錄執行。`ubuntu` 要與目標伺服器相同。打包指令會下載固定版本的 amd64 映像和 APT 套件，將離線包存到 `dist/`。

```bash
ubuntu=24.04
./install.sh bundle ifconfig-io --ubuntu "$ubuntu" --arch amd64
```

離線安裝：把 `dist/` 中產生的離線包複製到伺服器，從放置離線包的資料夾執行。若選了不同的 Ubuntu 版本，請改用實際檔名。安裝器會從 `image.tar` 載入映像；若沒有執行 systemd，請在 Docker 啟動後執行 `sudo docker image load --input ifconfig-io/image.tar` 手動載入。

```bash
archive=anm-ifconfig-io-ubuntu24.04-amd64.tar.gz
mkdir -p anm-ifconfig-io-offline &&
tar -xzf "$archive" -C anm-ifconfig-io-offline &&
cd anm-ifconfig-io-offline &&
sudo ./install.sh ifconfig-io --offline
```

未驗證 arm64 主機上的模擬執行、systemd 主機上的開機自動啟動，以及反向代理或 TLS 設定。

## 常駐服務

在伺服器上，保留安裝時的儲存庫或解包目錄，不要搬移；由 root 啟動服務時，該目錄應只允許信任的管理者寫入。預設用主機的 `80/tcp` 轉送到容器的 `8080/tcp`。要改主機埠，在 `ifconfig-io/.env` 設定 `HOST_PORT=8081`。

線上主機先安裝工具，再執行 `sudo docker compose -f ifconfig-io/compose.yaml pull` 下載上游映像，最後執行 `sudo ./install.sh ifconfig-io --service`。離線主機改用 `sudo ./install.sh ifconfig-io --offline --service`。服務安裝後會立即啟動，也會設定開機自動啟動；systemd 啟動時不會下載映像。

若不交由 systemd 管理，可直接使用 Compose 欄的指令。兩種方式擇一，不要同時管理同一個容器。

| 動作 | systemd | Docker Compose | 白話說明 |
| --- | --- | --- | --- |
| 啟動 | `sudo systemctl start ifconfig-io.service` | `sudo docker compose -f ifconfig-io/compose.yaml up -d` | 開始接受 HTTP 查詢。 |
| 停止 | `sudo systemctl stop ifconfig-io.service` | `sudo docker compose -f ifconfig-io/compose.yaml down` | 停止容器，但保留 `.env`。 |
| 查看狀態 | `systemctl status --no-pager ifconfig-io.service` | `sudo docker compose -f ifconfig-io/compose.yaml ps` | systemd 顯示啟動指令是否成功；Compose 顯示容器目前的狀態與主機埠。 |
| 查看日誌 | `sudo journalctl -u ifconfig-io.service -n 50 --no-pager` | `sudo docker compose -f ifconfig-io/compose.yaml logs --tail=50` | 分別查看服務啟停訊息和容器內的錯誤。 |

## 常見問題

**客戶端連不上？** 先用 `sudo docker compose -f ifconfig-io/compose.yaml ps` 檢查容器和主機埠。若映像缺失，線上先執行 `pull`，離線先載入離線包內的映像。

**Docker 或 `.env` 權限不足？** 用 `sudo` 操作 Docker，並用 `sudoedit` 修改以安裝器建立的 `.env`；不用把帳號加進具備等同 root 權限的 `docker` 群組。

**防火牆要開哪個埠？** 只允許預定的客戶端連入 `HOST_PORT/tcp`，不必另外對外開放容器的 `8080/tcp`。若與 SmokePing 同機，請為兩個服務設定不同的主機埠。
