#!/usr/bin/env bash
# anm-desc: 透過 UDP 量測來回延遲，並判斷掉包方向。
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    set -euo pipefail
    printf '請從 repo 根目錄執行 sudo ./install.sh 2ping。\n' >&2
    exit 1
fi

anm_packages() { printf '%s\n' 2ping; }
anm_install() { :; }

# --service 安裝、啟用並啟動本 repo 的服務。
# 啟動：sudo systemctl start 2ping.service
# 停止：sudo systemctl stop 2ping.service
# 狀態：systemctl status --no-pager 2ping.service
# 日誌：sudo journalctl -u 2ping.service -n 50 --no-pager
anm_service() { install_systemd_unit 2ping/2ping.service 2ping.service; }
anm_bundle_extra() { :; }
