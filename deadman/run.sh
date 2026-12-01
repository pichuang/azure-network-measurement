#!/usr/bin/env bash
set -euo pipefail

# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"

usage() {
    cat <<'EOF'
用法：CONFIG=<設定檔路徑> ./deadman/run.sh

環境變數：
  CONFIG       設定檔，預設為 repo 內的 deadman/azure.conf
  SCALE        往返時間圖每格代表的毫秒數，預設 10
  ASYNC        設為 1 時非同步探測，預設 0
  BLINK_ARROW  設為 1 時讓探測箭頭閃爍，需搭配 ASYNC=1，預設 0
  LOG_DIR      設定時將每個目標的量測結果寫入此資料夾

請在互動式終端執行，按 Ctrl+C 結束。含 TCP 探測時需用 sudo。
EOF
}

if (( $# == 1 )) && [[ $1 == --help || $1 == -h ]]; then
    usage
    exit 0
fi
(( $# == 0 )) || die "請用環境變數指定參數；用 ./deadman/run.sh --help 查看用法。"

config=${CONFIG:-"$(repo_root)/deadman/azure.conf"}
[[ -f $config && -r $config ]] || die "找不到或無法讀取設定檔：$config"
scale=${SCALE:-10}
async=${ASYNC:-0}
blink=${BLINK_ARROW:-0}
[[ $scale =~ ^[1-9][0-9]*$ ]] || die "SCALE 必須是正整數。"
[[ $async == 0 || $async == 1 ]] || die "ASYNC 僅接受 0 或 1。"
[[ $blink == 0 || ( $blink == 1 && $async == 1 ) ]] ||
    die "BLINK_ARROW 僅接受 0 或 1；使用 1 時需要設定 ASYNC=1。"

command -v deadman >/dev/null || die "找不到 deadman，請從 repo 根目錄執行 sudo ./install.sh deadman。"
[[ -t 0 && -t 1 && -n ${TERM:-} && $TERM != dumb ]] || die "請在支援 curses 的互動式終端執行 deadman。"
args=(--scale "$scale")
if [[ $async == 1 ]]; then
    args+=(--async-mode)
fi
if [[ $blink == 1 ]]; then
    args+=(--blink-arrow)
fi
if [[ -n ${LOG_DIR:-} ]]; then
    args+=(--logging "$LOG_DIR")
fi
exec deadman "${args[@]}" -- "$config"
