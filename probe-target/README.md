# probe-target

## 一句話

在 Linux 目標主機確認探測封包是否抵達、主機有沒有回應，以及近幾天有哪些來源在探測。

## 什麼時候用

- 想確認外部 ping 或 traceroute 的封包有沒有抵達目標。
- 想分辨 TCP 連不上是沒看到請求、主機拒絕，還是回應沒有回到客戶端。
- 想長期留存連入探測，並按來源、目的埠或時段查看報表。

## 30 秒上手

先在 Linux 目標主機[安裝工具](#安裝方式)，再執行 `ip -br -4 addr` 查出接收探測的介面與 IPv4。`LOCAL_IP` 填該介面上的位址；若經過 NAT，這可能與外部連入的公開位址不同。`SOURCE_IP` 填目標主機實際會看到的測試機來源 IPv4。

```bash
IFACE=eth0
LOCAL_IP=10.0.0.12
SOURCE_IP=198.51.100.27
sudo IPWATCH_IFACE="$IFACE" IPWATCH_HOST="$LOCAL_IP" ipwatch "$SOURCE_IP"
```

保持 `ipwatch` 開啟。在外部測試機把 `TARGET_IP` 換成能連到的目標 IPv4，再傳送 3 次 ping。

```bash
TARGET_IP=203.0.113.10
ping -c 3 "$TARGET_IP"
```

先看目標主機有沒有印出 `ECHO-REQUEST`，再看有沒有 `ECHO-REPLY`。按 `Ctrl+C` 停止 `ipwatch` 並查看統計。

## 常用範例

| 我想… | 指令 | 白話說明 |
| --- | --- | --- |
| 在目標主機比對 TCP 443 封包 | `sudo SOURCE_IP=198.51.100.27 IPWATCH_IFACE=eth0 IPWATCH_HOST=10.0.0.12 IPWATCH_PORT=443 ./probe-target/run.sh watch` | 從儲存庫根目錄監看指定來源與本機之間的 TCP 443 封包，也會顯示 ICMP。 |
| 從外部測試 TCP 443 | `nc -zv -w 3 203.0.113.10 443` | 嘗試連線 3 秒，再到目標主機對照 `ipwatch` 的握手或拒絕訊息。 |
| 從外部做 ICMP traceroute | `sudo traceroute -I 203.0.113.10` | 用 ICMP echo 測路徑；即使中間的節點不回應，仍可在目標主機確認探測是否抵達。 |
| 從外部做預設 UDP traceroute | `traceroute -n 203.0.113.10` | 送 UDP 探測，不做名稱查詢；在目標主機確認有沒有 `UDP-PROBE` 或 `PORT-UNREACH`。 |
| 查今天的探測 | `sudo scanreport --no-asn` | 從本機紀錄彙整今天的探測，不會連外。 |
| 查最近 7 天的探測 | `sudo SCANREPORT_RANGE=7d ./probe-target/run.sh report` | 從儲存庫根目錄查含今天在內的 7 天，不會連外。 |
| 查指定日期的探測 | `sudo scanreport 2026-12-01` | 只讀指定日期的紀錄，日期以目標主機的本地時間為準。 |
| 查詢可調參數 | `./probe-target/run.sh --help` | 顯示 `watch`、`report` 及可直接傳參數的 `ipwatch`、`scanreport` 模式，不開始擷取或讀取紀錄。 |

`scanreport` 預設不連外，`Nd` 最多查 366 天；若紀錄不在預設目錄，直接執行 `scanreport` 時用 `--dir`，用 `run.sh report` 時設 `SCANLOG_DIR`。啟用 `--asn`（或 `run.sh report` 的 `SCANREPORT_ASN=1`）才會用 `nc` 將前 15 名中未快取的來源 IP 送到外部 WHOIS 服務。確認能對外提供這些 IP 後才開啟。`scanreport` 本身另支援 `SCANREPORT_CACHE`，可換掉預設的 `/var/cache/scanlog/asn.tsv`。

## 看懂輸出

`ipwatch` 封包輸出範例：

```text
00:00:01.125  ← IN   ICMP -              ECHO-REQUEST  ping 請求
00:00:01.250  → OUT  ICMP -              ECHO-REPLY    ping 回應
```

由左到右是封包時間（精確到毫秒）、進出方向、協定、埠（ICMP 沒有埠，顯示 `-`）、事件名稱及白話說明。看到 `ECHO-REQUEST` 表示監看的介面有收到請求；看到 `ECHO-REPLY` 表示該介面送出回應，但不代表外部測試機已收到。

TCP 的 `SYN` → `SYN-ACK` → `ACK` 表示完成握手；`RST` 表示連線被拒絕或重設。UDP 探測若有 `PORT-UNREACH`，表示收到 ICMP 埠不可達。`NO-RESPONSE` 只表示 1 秒內未觀察到回應；沒有待回應探測且閒置 2 秒後會印分隔線，可用 `IPWATCH_GAP` 調整閒置時間。

`scanreport` 的來源表節錄範例：

```text
scanlog 報表：2026-12-01（共 1 天的紀錄）
總筆數 7、不重複來源 3

── 前 15 名來源 ──
   筆數  來源IP        ASN  組織  協定/埠
    3  198.51.100.7    -    -     UDP/33434,UDP/33435
```

摘要列出實際讀到幾天的紀錄、探測總筆數與不重複來源數。表格先看 `筆數` 和 `來源IP`；`ASN` 與 `組織` 未查詢時是 `-`，`協定/埠` 是該來源使用過的探測類型。報表也列出前 15 名目的埠及每小時探測量。

## 安裝方式

| 方式 | 指令與用途 |
| --- | --- |
| Ubuntu 直接安裝 | 在 Ubuntu 22.04 或 24.04 目標主機的儲存庫根目錄執行 `sudo ./install.sh probe-target`；要安裝 `scanlog` 時加 `--service`。 |
| 遠端安裝 | 新版安裝器發布後，在 Bash 執行 `(set -o pipefail; curl -fsSL https://raw.githubusercontent.com/pichuang/azure-network-measurement/main/install.sh \| sudo bash -s -- probe-target)`，把檔案放到 `/opt/azure-network-measurement` 並安裝 probe-target。 |
| Docker | 映像發布後，用 `ghcr.io/pichuang/anm-probe-target` 在目標主機擷取封包，或掛載紀錄目錄產生報表，指令見下方。 |
| 離線安裝 | 在線上主機打包後，在相同 Ubuntu 版本及架構的目標主機解開安裝。 |

`ipwatch` 與 `scanreport` 是 CLI，安裝器會把指令及其 AWK 檔放到 `/opt/probe-target`，並在 `/usr/local/bin` 建立指令連結。根安裝器會安裝 `gawk`、`tcpdump`、`iproute2` 和 `netcat-openbsd`；`scanlog` 還會用到 Ubuntu 基本系統中 `util-linux` 提供的 `flock`。

Docker：在有權擷取封包的 Linux 目標主機執行。把 `IFACE` 換成接收探測的介面，`HOST` 換成本機位址，`SOURCE` 換成探測來源。

```bash
IFACE=eth0
HOST=203.0.113.10
SOURCE=198.51.100.7
docker run --rm -it --network host --cap-add NET_RAW -e IPWATCH_IFACE="$IFACE" -e IPWATCH_HOST="$HOST" ghcr.io/pichuang/anm-probe-target ipwatch "$SOURCE"
```

使用 Podman 擷取 Linux 主機封包時，改用 `sudo podman run`，並保留 `--network host` 與 `--cap-add NET_RAW`。`ipwatch` 也需要容器內的 root 權限。在 macOS 上，容器的主機網路是 Linux 虛擬機的網路。

查看報表時，將紀錄資料夾唯讀掛載即可，不需要主機網路或 `NET_RAW`。把 `LOGS` 換成存放 scanlog 紀錄的絕對路徑。

```bash
LOGS=/var/log/scanlog
docker run --rm --network none -v "$LOGS:/logs:ro" ghcr.io/pichuang/anm-probe-target scanreport 7d --dir /logs
```

常駐記錄仍在目標主機上用 systemd 執行，不透過此映像啟動 `scanlog`。

要固定遠端版本或先檢查再執行，見[遠端安裝說明](../README.md#curl--bash-遠端安裝)；把工具名稱 `iperf3` 改為 `probe-target`。先檢查時也請查閱 `probe-target/install.sh`。

離線打包：在有網路且裝有 Podman 或 Docker 的主機，從儲存庫根目錄執行。`ubuntu` 和 `arch` 都要與目標相同。打包器會把 `probe-target/tools/` 和所需套件收進離線包，存到 `dist/`。

```bash
ubuntu=24.04
arch=amd64
./install.sh bundle probe-target --ubuntu "$ubuntu" --arch "$arch"
```

離線安裝：把 `dist/` 中產生的離線包複製到目標主機，從放置離線包的資料夾執行。若選了不同版本或架構，請改用實際檔名。若要安裝 `scanlog`，在最後一條指令加 `--service`。

```bash
archive=anm-probe-target-ubuntu24.04-amd64.tar.gz
mkdir -p anm-probe-target-offline &&
tar -xzf "$archive" -C anm-probe-target-offline &&
cd anm-probe-target-offline &&
sudo ./install.sh probe-target --offline
```

## 常駐服務

`scanlog.service` 在目標主機記錄封包，`scanlog-prune.timer` 每日觸發清理；兩者都不開監聽埠。從可信任的儲存庫根目錄安裝，再設定 `/etc/default/scanlog`：

```bash
sudo ./install.sh probe-target --service
ip -br -4 addr
sudoedit /etc/default/scanlog
```

第一條指令建立專用帳號、安裝服務單元並保留既有設定；離線安裝要加 `--offline`。第二條列出介面和 IPv4；第三條開啟設定檔，填上 `SCANLOG_IFACE` 及 `SCANLOG_HOST`。尚未填設定或未執行 systemd 時，安裝器只安裝單元，不啟動服務。填好後，在有 systemd 的主機重跑第一條指令，或用下表指令啟用。

| 動作 | 指令 | 白話說明 |
| --- | --- | --- |
| 啟動並設為開機自動啟動 | `sudo systemctl enable --now scanlog.service scanlog-prune.timer` | 立即開始記錄，並排程每日清理。 |
| 停止 | `sudo systemctl stop scanlog.service scanlog-prune.timer` | 停止記錄與定時清理，保留既有紀錄。 |
| 查看狀態 | `systemctl status --no-pager scanlog.service scanlog-prune.timer` | 確認擷取服務與計時器是否啟用。 |
| 查看日誌 | `sudo journalctl -u scanlog.service -n 50 --no-pager` | 查看最近 50 筆擷取服務日誌，找出介面或權限錯誤。 |

`scanlog` 記錄 TCP SYN（不含 ACK）、UDP 與 ICMP echo request，排除 link-local 來源的 TCP 179 與 UDP 來源埠 53、123。`/var/log/scanlog/YYYY-MM-DD.log` 使用系統本地時間，TSV 欄位依序為時間、來源 IP、協定、目的埠或 `echo`。單日預設上限 50 MiB（`SCANLOG_MAXDAY` 以位元組設定）；每日清理超過 30 天的檔案，總量目標為 200 MiB，當天紀錄即使超出總量也會保留。

若改用其他紀錄目錄，請先建立僅 `scanlog` 可寫的實體目錄，再修改 `SCANLOG_DIR`。用 `systemctl edit` 在擷取與清理單元的 `[Service]` 重設 `ReadWritePaths=`，並新增指定新目錄的 `ReadWritePaths=`。重啟擷取服務，查報表時也指向新目錄。若從舊的 `systemctl link` 安裝升級，先停止舊服務、備份紀錄，確認 `scanlog` 帳號可讀寫，再用 `systemctl reenable` 更新兩個單元的啟用連結。

## 常見問題

**外部連不到或看不到封包？** 先用 `ip -br -4 addr` 核對目標介面和 NAT 後的本機 IPv4，再用外部主機重測；從同一網路測試不一定經過相同路徑。封包未抵達時查外層防火牆及路由；看到回應但外部沒收到時查回程路徑。

**權限錯誤？** `ipwatch` 需要 `sudo` 擷取封包；只有 `scanlog` 的擷取服務需要 `CAP_NET_RAW`。`scanreport` 讀不到紀錄時，請用 `sudo` 或有讀取權限的帳號。

**防火牆要開哪個埠？** ping 需要 ICMP echo；TCP 測試要允許指定的 TCP 埠（例如 `443/tcp`），而且主機要有服務監聽才能完成握手。預設 UDP traceroute 可先檢查外層規則是否允許 `33434–33534/udp`，再確認主機是否允許回送 ICMP 埠不可達。若用 UFW，先執行 `sudo ufw status numbered` 查看規則順序；不要對正在提供服務的 UDP 埠加拒絕規則。
