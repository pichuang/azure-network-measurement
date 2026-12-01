#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

usage() {
    cat <<'EOF'
用法：TARGET=<目標位址> ./mtr/run.sh [interactive|report|tcp]

模式：
  interactive  在終端即時顯示 ICMP 量測結果（預設，按 q 結束）
  report       將 ICMP 量測結果存成 ./report/ 內的文字報告
  tcp          用 TCP SYN 探測指定的埠，並將結果存成文字報告

環境變數：
  TARGET       必填，目標的 IP 位址或主機名稱
  COUNT        ICMP 或 TCP 報告的探測輪數，預設 10
  TCP_PORT     TCP 模式的目的埠，預設 443
EOF
}

(( $# <= 1 )) || die "一次只能指定一種模式，請用 ./mtr/run.sh --help 查看用法。"
mode=${1-interactive}
case "$mode" in
    --help|-h) usage; exit 0 ;;
    interactive|report|tcp) ;;
    *) die "未知的量測模式：$mode；請用 ./mtr/run.sh --help 查看用法。" ;;
esac
[[ -n ${TARGET:-} && $TARGET != -* ]] || die "請設定 TARGET 為有效的 IP 位址或主機名稱。"
command -v mtr >/dev/null || die "找不到 mtr，請從 repo 根目錄執行 sudo ./install.sh mtr。"

if [[ $mode == interactive ]]; then
    exec mtr --show-ips --order 'LSDR BWV JM' -- "$TARGET"
fi

count=${COUNT:-10}
[[ $count =~ ^[1-9][0-9]*$ ]] || die "COUNT 必須是正整數。"
args=(--report --report-wide --no-dns --report-cycles "$count" --order 'LSDR NBAW VG JMXI')
target_label=${TARGET//[^a-zA-Z0-9_.-]/_}
if [[ $mode == tcp ]]; then
    port=${TCP_PORT:-443}
    if [[ ! $port =~ ^[1-9][0-9]{0,4}$ ]] || (( port > 65535 )); then
        die "TCP_PORT 必須是 1 到 65535 的整數。"
    fi
    args+=(--tcp --port "$port")
    target_label+="-tcp-$port"
fi

mkdir -p -- report || die "無法建立 ./report/。"
timestamp=$(date -u +'%Y%m%dT%H%M%S.%NZ')
report="report/mtr-$target_label-$timestamp.txt"
scratch=$(mktemp report/.mtr.XXXXXXXX) || die "無法建立暫存報告。"
trap 'rm -f -- "$scratch"' EXIT
mtr "${args[@]}" -- "$TARGET" > "$scratch" ||
    die "mtr 量測失敗；請確認目標、探測權限與防火牆設定。"
chmod 0644 -- "$scratch" || die "無法設定報告權限：$report"
mv -- "$scratch" "$report" || die "無法儲存報告：$report"
printf '已儲存報告：%s\n' "$report"
