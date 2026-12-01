#!/usr/bin/env bash
# anm-desc: 量測 TCP 來回延遲、負載下延遲與吞吐量。
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    set -euo pipefail
    printf '請從 repo 根目錄執行 sudo ./install.sh sockperf。\n' >&2
    exit 1
fi

anm_packages() { printf '%s\n' sockperf; }
anm_install() { :; }

# --service 安裝、啟用並啟動本 repo 的服務。
# 啟動：sudo systemctl start sockperf.service
# 停止：sudo systemctl stop sockperf.service
# 狀態：systemctl status --no-pager sockperf.service
# 日誌：sudo journalctl -u sockperf.service -n 50 --no-pager
anm_service() { install_systemd_unit sockperf/sockperf.service sockperf.service; }
anm_bundle_extra() { :; }
