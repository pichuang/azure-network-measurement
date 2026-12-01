#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

usage() {
    cat <<'EOF'
用法：sudo DEV=<網路介面> ./tc/run.sh <delay|loss|corrupt|duplicate|show|clear>

模式：
  delay      增加送出封包的延遲
  loss       隨機丟棄送出封包
  corrupt    隨機損毀送出封包
  duplicate  隨機複製送出封包
  show       顯示該介面的排程規則
  clear      移除本腳本加入的 netem 根規則

環境變數：
  DEV          網路介面，預設 eth0
  LATENCY      基本延遲，預設 100ms
  JITTER       可選，延遲變動量，例如 10ms
  LOSS         掉包比例，預設 0.1%
  CORRUPT      損毀比例，預設 0.1%
  DUPLICATE    重複比例，預設 1%
  CORRELATION  可選，與前次結果的關聯比例，適用於 loss 或有 JITTER 的 delay

規則會影響整個介面的送出流量。請勿在遠端 SSH 使用的介面上設定。
EOF
}

run_tc() {
    {
        printf '執行：'
        printf ' %q' tc "$@"
        printf '\n'
    } >&2
    tc "$@" || die "tc 指令失敗；請確認介面、核心 netem 支援及權限。"
}

(( $# == 1 )) || die "請指定一種模式；用 ./tc/run.sh --help 查看用法。"
mode=$1
case "$mode" in
    --help|-h) usage; exit 0 ;;
    delay|loss|corrupt|duplicate|show|clear) ;;
    *) die "未知的模式：$mode；請用 ./tc/run.sh --help 查看用法。" ;;
esac
(( EUID == 0 )) || die "tc 需要 root 權限，請用 sudo 執行。"
command -v tc >/dev/null || die "找不到 tc，請從 repo 根目錄執行 sudo ./install.sh tc。"

dev=${DEV:-eth0}
handle=a11:
args=(qdisc add dev "$dev" root handle "$handle" netem "$mode")
case "$mode" in
    delay)
        args+=("${LATENCY:-100ms}")
        if [[ -n ${JITTER:-} ]]; then
            args+=("$JITTER")
        elif [[ -n ${CORRELATION:-} ]]; then
            die "delay 要使用 CORRELATION 時，請同時設定 JITTER。"
        fi
        ;;
    loss) args+=("${LOSS:-0.1%}") ;;
    corrupt) args+=("${CORRUPT:-0.1%}") ;;
    duplicate) args+=("${DUPLICATE:-1%}") ;;
    show)
        run_tc qdisc show dev "$dev"
        exit 0 ;;
    clear)
        rules=$(run_tc qdisc show dev "$dev" root)
        if [[ $rules == "qdisc netem $handle root "* ]]; then
            run_tc qdisc del dev "$dev" root handle "$handle"
        else
            log "介面 $dev 沒有本腳本加入的 netem 根規則。"
        fi
        exit 0 ;;
esac
if [[ ( $mode == delay || $mode == loss ) && -n ${CORRELATION:-} ]]; then
    args+=("$CORRELATION")
fi
run_tc "${args[@]}"
