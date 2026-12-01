#!/usr/bin/env bash
set -euo pipefail

dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
# shellcheck source=lib/common.sh
source "$dir/../lib/common.sh"

usage() {
    cat <<'EOF'
用法：./probe-target/run.sh <watch|report|ipwatch|scanreport>

watch   監看 SOURCE_IP 與本機之間的封包。設定 IPWATCH_IFACE、IPWATCH_HOST；
        可用 IPWATCH_PORT 篩選埠、IPWATCH_GAP 調整分隔線的閒置秒數。
report  彙整 scanlog 紀錄。SCANREPORT_RANGE 可指定日期或天數（預設今天）；
        SCANLOG_DIR 可指定紀錄目錄；SCANREPORT_ASN=1 才會連外查詢 ASN。
ipwatch <IPv4> [埠]      直接傳入 ipwatch 參數。
scanreport [日期或天數]  直接傳入 scanreport 參數，可用 --dir 或 --asn。
EOF
}

case "${1:-}" in
    ipwatch|scanreport)
        tool=$1
        shift
        exec "$dir/tools/$tool" "$@"
        ;;
esac
(( $# == 1 )) || die '請指定模式；用 ./probe-target/run.sh --help 查看用法。'
case "$1" in
    watch)
        [[ -n ${SOURCE_IP:-} ]] || die '請設定 SOURCE_IP（測試機的來源 IPv4 位址）。'
        args=("$SOURCE_IP")
        if [[ -n ${IPWATCH_PORT:-} ]]; then args+=("$IPWATCH_PORT"); fi
        exec "$dir/tools/ipwatch" "${args[@]}"
        ;;
    report)
        [[ ${SCANREPORT_RANGE:-} != -* ]] || die 'SCANREPORT_RANGE 請填日期或天數，不接受選項。'
        case "${SCANREPORT_ASN:-0}" in
            0) args=(--no-asn) ;;
            1) args=(--asn) ;;
            *) die 'SCANREPORT_ASN 必須是 0 或 1。' ;;
        esac
        if [[ -n ${SCANREPORT_RANGE:-} ]]; then args+=("$SCANREPORT_RANGE"); fi
        exec "$dir/tools/scanreport" "${args[@]}"
        ;;
    -h|--help) usage ;;
    *) die "未知模式：$1；請用 ./probe-target/run.sh --help 查看用法。" ;;
esac
