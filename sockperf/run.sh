#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

usage() {
    cat <<'EOF'
用法：TARGET=<伺服器位址> ./sockperf/run.sh [ping-pong|under-load|throughput]

模式：
  ping-pong   每次收到回覆再送下一筆，量測 TCP 來回延遲（預設）
  under-load  持續傳送 TCP 訊息，抽樣量測負載下的來回延遲
  throughput  往伺服器傳送 TCP 訊息，量測客戶端傳送速率

環境變數：
  TARGET    必填，伺服器的 IP 位址或主機名稱
  PORT      伺服器 TCP 連接埠，預設 11111
  TIME      量測秒數，預設 10
  MSG_SIZE  每筆訊息的位元組數，預設 14
  MPS       每秒傳送訊息數或 max，under-load 預設 10000，其餘預設 max

範例：
  TARGET=203.0.113.10 ./sockperf/run.sh ping-pong
  TARGET=203.0.113.10 TIME=20 MPS=5000 ./sockperf/run.sh under-load
  TARGET=203.0.113.10 MSG_SIZE=1500 ./sockperf/run.sh throughput
EOF
}

(( $# <= 1 )) || die "一次只能指定一種模式，請用 ./sockperf/run.sh --help 查看用法。"
mode=${1-ping-pong}
if [[ $mode == --help || $mode == -h ]]; then
    usage
    exit 0
fi

[[ -n ${TARGET:-} ]] || die "請設定 TARGET（伺服器 IP 位址或主機名稱）；用 ./sockperf/run.sh --help 查看範例。"
args=(--tcp --ip "$TARGET" --port "${PORT:-11111}" --time "${TIME:-10}" --msg-size "${MSG_SIZE:-14}")
case "$mode" in
    ping-pong|under-load) args+=(--full-rtt) ;;
    throughput) ;;
    *) die "未知的量測模式：$mode；請用 ./sockperf/run.sh --help 查看用法。" ;;
esac
if [[ -n ${MPS:-} ]]; then
    args+=(--mps "$MPS")
fi
command -v sockperf >/dev/null || die "找不到 sockperf，請從 repo 根目錄執行 sudo ./install.sh sockperf。"
exec sockperf "$mode" "${args[@]}"
