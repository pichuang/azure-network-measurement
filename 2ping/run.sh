#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

usage() {
    cat <<'EOF'
用法：TARGET=<伺服器位址> ./2ping/run.sh [ping|adaptive|adjusted]

模式：
  ping      以固定間隔量測來回延遲與掉包（預設）
  adaptive  依來回延遲調整探測間隔（--adaptive）
  adjusted  自適應探測，並從來回延遲扣除對端處理時間（--subtract-peer-host-latency）

環境變數：
  TARGET  必填，伺服器的 IP 位址或主機名稱
  PORT    伺服器 UDP 連接埠，預設 15998
  COUNT   探測次數，預設 5

範例：
  TARGET=203.0.113.10 ./2ping/run.sh ping
  TARGET=10.0.0.10 COUNT=20 ./2ping/run.sh adaptive
  TARGET=203.0.113.10 COUNT=1000 ./2ping/run.sh adjusted
EOF
}

(( $# <= 1 )) || die "一次只能指定一種模式，請用 ./2ping/run.sh --help 查看用法。"
mode=${1-ping}
if [[ $mode == --help || $mode == -h ]]; then
    usage
    exit 0
fi

[[ -n ${TARGET:-} ]] || die "請設定 TARGET（伺服器 IP 位址或主機名稱）；用 ./2ping/run.sh --help 查看範例。"
args=(--quiet --port "${PORT:-15998}" --count "${COUNT:-5}")
case "$mode" in
    ping) ;;
    adaptive) args+=(--adaptive) ;;
    adjusted) args+=(--adaptive --subtract-peer-host-latency) ;;
    *) die "未知的量測模式：$mode；請用 ./2ping/run.sh --help 查看用法。" ;;
esac
command -v 2ping >/dev/null || die "找不到 2ping，請從 repo 根目錄執行 sudo ./install.sh 2ping。"
exec 2ping "${args[@]}" -- "$TARGET"
