#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

usage() {
    cat <<'EOF'
用法：TARGET=<伺服器位址> ./iperf3/run.sh [tcp|reverse|udp|parallel]

模式：
  tcp       測客戶端送往伺服器的 TCP 吞吐量（預設）
  reverse   測伺服器送往客戶端的 TCP 吞吐量（-R）
  udp       以指定速率傳送 UDP，量測吞吐量與掉包（-u）
  parallel  用多條 TCP 串流同時傳送（-P）

環境變數：
  TARGET     必填，伺服器的 IP 位址或主機名稱
  PORT       伺服器連接埠，預設 5201
  TIME       量測秒數，預設 10
  PARALLEL   僅 parallel 模式使用，串流數預設 1
  BANDWIDTH  僅 udp 模式使用，傳送速率預設 10M（10 Mbit/s）

範例：
  TARGET=iperf-server.example ./iperf3/run.sh tcp
  TARGET=iperf-server.example PORT=5201 TIME=20 ./iperf3/run.sh reverse
  TARGET=iperf-server.example BANDWIDTH=20M ./iperf3/run.sh udp
  TARGET=iperf-server.example PARALLEL=4 ./iperf3/run.sh parallel
EOF
}

(( $# <= 1 )) || die "一次只能指定一種模式，請用 ./iperf3/run.sh --help 查看用法。"
mode=${1-tcp}
if [[ $mode == --help || $mode == -h ]]; then
    usage
    exit 0
fi

[[ -n ${TARGET:-} ]] || die "請設定 TARGET（伺服器 IP 位址或主機名稱）；用 ./iperf3/run.sh --help 查看範例。"
args=(-c "$TARGET" -p "${PORT:-5201}" -t "${TIME:-10}")
case "$mode" in
    tcp) ;;
    reverse) args+=(-R) ;;
    udp) args+=(-u -b "${BANDWIDTH:-10M}") ;;
    parallel) args+=(-P "${PARALLEL:-1}") ;;
    *) die "未知的量測模式：$mode；請用 ./iperf3/run.sh --help 查看用法。" ;;
esac
command -v iperf3 >/dev/null || die "找不到 iperf3，請從 repo 根目錄執行 sudo ./install.sh iperf3。"
exec iperf3 "${args[@]}"
