#!/usr/bin/env bash
# anm-desc: 逐跳量測網路路徑的延遲、掉包與抖動。
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    printf '請從 repo 根目錄執行 sudo ./install.sh mtr。\n' >&2
    exit 1
fi

anm_packages() { printf '%s\n' mtr-tiny; }
anm_install() { :; }
anm_bundle_extra() { :; }
