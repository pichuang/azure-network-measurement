#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

usage() {
    cat <<'EOF'
用法：TARGET=<查詢目標> ./asn/run.sh [lookup|trace|json]

模式：
  lookup  查詢 ASN 與路由資料，不追蹤路徑（預設）
  trace   查詢資料，並追蹤到 IP 或主機名稱的路徑
  json    查詢資料，以 JSON 輸出，不追蹤路徑

環境變數：
  TARGET  必填，IP 位址、主機名稱、CIDR 或 ASN

一般查詢會把目標送到上游資料服務。只查詢獲准對外送出的目標。
EOF
}

(( $# <= 1 )) || die "一次只能指定一種模式，請用 ./asn/run.sh --help 查看用法。"
mode=${1-lookup}
case "$mode" in
    --help|-h) usage; exit 0 ;;
    lookup) args=(-n) ;;
    trace) args=(-t) ;;
    json) args=(-j -n) ;;
    *) die "未知的查詢模式：$mode；請用 ./asn/run.sh --help 查看用法。" ;;
esac

[[ ${TARGET:-} =~ ^[a-zA-Z0-9:][a-zA-Z0-9.:%/_-]*$ ]] ||
    die "請設定 TARGET 為單一 IP 位址、主機名稱、CIDR 或 ASN。"
command -v asn >/dev/null || die "找不到 asn，請從 repo 根目錄執行 sudo ./install.sh asn。"

# 非互動時讓上游讀取參數，而不是從標準輸入等待目標。
[[ -t 0 && -n ${TERM:-} ]] || export TERM=dumb
exec asn "${args[@]}" "$TARGET"
