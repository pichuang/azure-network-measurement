#!/usr/bin/env bash
# anm-desc: 為指定介面的送出流量模擬延遲、掉包、損毀或重複。
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    printf '請從 repo 根目錄執行 sudo ./install.sh tc。\n' >&2
    exit 1
fi

anm_packages() { printf '%s\n' iproute2; }
anm_install() { :; }
anm_bundle_extra() { :; }
