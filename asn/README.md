# asn

## 一句話

用 [nitefood/asn](https://github.com/nitefood/asn) 查詢 IP 由哪個自治系統（ASN）公告，以及該路由是否通過 RPKI 驗證。

## 什麼時候用

- 想知道公有 IP 所在的 BGP 網段與公告它的網路業者。
- 想檢查 BGP 公告與 RPKI 授權是否一致。
- 想在排查外部連線時，比對從查詢主機到目標的路徑經過哪些自治系統。

## 30 秒上手

在有網路的查詢主機[安裝 asn](#安裝方式)。從 repo 根目錄執行，把 `TARGET` 換成你獲准對外查詢的公有 IP。範例位址保留給文件使用，不會有真實的 BGP 公告。

```bash
TARGET=203.0.113.10
TARGET="$TARGET" ./asn/run.sh lookup
```

先找公告該網段的 ASN，再看 RPKI 驗證結果。查詢會把目標送到上游資料服務；不要查詢內部網路位址或未核准的目標。

## 常用範例

| 我想… | 指令 | 白話說明 |
| --- | --- | --- |
| 查詢 IP 的公告來源 | `TARGET=203.0.113.10 ./asn/run.sh lookup` | 查詢上游註冊和路由資料，不追蹤路徑。 |
| 看路徑經過哪些網路 | `TARGET=203.0.113.10 ./asn/run.sh trace` | 從查詢主機探測到目標，並顯示各跳所屬的自治系統。 |
| 把查詢結果交給程式處理 | `TARGET=203.0.113.10 ./asn/run.sh json` | 輸出 JSON，方便擷取 ASN 或公告網段，不追蹤路徑。 |
| 查看用法 | `./asn/run.sh --help` | 顯示繁體中文說明，不會送出查詢。 |

## 看懂輸出

下列是 `json` 模式的欄位節錄。位址、網段和 ASN 都是示意值，不代表這個保留網段真的有公告。

```text
{
  "target": "203.0.113.10",
  "result": "ok",
  "results": [{
    "ip": "203.0.113.10",
    "routing": {
      "is_announced": true,
      "net_range": "203.0.113.0/24",
      "as_number": "64500",
      "roa_validity": "valid"
    }
  }]
}
```

| 欄位 | 怎麼看 |
| --- | --- |
| `target`／`results[].ip` | 查詢目標／這筆結果對應的 IP。查主機名稱時，一次可能有多筆結果。 |
| `result` | 查詢是否成功；`ok` 不代表目標有公開路由。 |
| `routing.is_announced`／`routing.net_range` | 網段是否有 BGP 公告，以及涵蓋該 IP 的公告網段。 |
| `routing.as_number` | 公告該網段的起源自治系統編號。 |
| `routing.roa_validity` | 路由公告與 RPKI 授權的比對結果；`valid` 代表起源 ASN 與網段長度符合授權。 |

## 安裝方式

在發起查詢的主機安裝。Ubuntu 安裝支援 22.04 與 24.04。

| 方式 | 指令與用途 |
| --- | --- |
| Ubuntu 直接安裝 | 在 repo 根目錄執行 `sudo ./install.sh asn`；固定版本的上游腳本會安裝到 `/usr/local/bin/asn`。 |
| 遠端安裝 | 執行 `curl -fsSL https://raw.githubusercontent.com/pichuang/azure-network-measurement/main/install.sh \| sudo bash -s -- asn`；repo 會放在 `/opt/azure-network-measurement`。 |
| Docker | 執行 `docker run --rm -it -e TARGET=203.0.113.10 ghcr.io/pichuang/anm-asn lookup`，查詢路由資料，不追蹤路徑。 |
| 離線安裝 | 在有網路且裝有 `curl`、`sha256sum` 及 Podman 或 Docker 的主機執行 `./install.sh bundle asn --ubuntu 24.04`。選擇與目標相同的 Ubuntu 版本和架構；把 `dist/` 中產生的離線包複製到目標主機，解開後執行 `sudo ./install.sh asn --offline`。安裝只讀取包內的腳本與套件；實際查詢仍需要網路。 |

## 常駐服務

不適用。本 repo 不再安裝 ASN 網頁服務。舊的 `asn.service` 以 `nobody` 身分在所有 IPv4 介面監聽 `49200/tcp`；上游服務沒有內建驗證，且會動態組合監聽指令，故本次只支援 CLI。如曾啟用舊服務，請在原主機上執行 `sudo systemctl disable --now asn.service`，確認不再監聽該埠。

## 常見問題

**沒有 ASN 或公告網段？** 先確認查的是獲准對外查詢的公有 IP。內部位址或文件保留位址通常不會出現在公開 BGP 路由表。

**查詢逾時，要開哪個埠？** CLI 不需要入站埠。檢查主機能否查詢 DNS，以及防火牆是否允許連到上游資料服務的 `443/tcp` 和 WHOIS 的 `43/tcp`。

**需要 root 嗎？** 安裝需要 `sudo`，一般查詢不需要。若 `trace` 出現 raw socket 權限錯誤，檢查套件安裝的 `mtr-packet` 權限，並確認網路允許探測封包和回應。
