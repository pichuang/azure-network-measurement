#!/usr/bin/env bash
# anm-desc: 量測兩台主機之間的 TCP 或 UDP 吞吐量。
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    set -euo pipefail
    printf '請從 repo 根目錄執行 sudo ./install.sh iperf3。\n' >&2
    exit 1
fi

# 根入口用 source 載入本檔，用前 20 行的 anm-desc 列出工具。
# anm_packages 與 anm_bundle_extra 分別逐行輸出套件名稱與 repo 相對路徑。
# anm_install 在線上與離線安裝套件後執行，須可重跑且不連網。
# anm_service 只在指定 --service 時呼叫，沒有服務的工具可省略。
anm_packages() { printf '%s\n' iperf3; }
anm_install() { :; }
anm_service() { install_systemd_unit iperf3/iperf3.service iperf3.service; }
anm_bundle_extra() { :; }
