#!/usr/bin/env bash
# anm-desc: 在目標主機查看探測封包、常駐記錄與彙整報表。
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    printf '請從 repo 根目錄執行 sudo ./install.sh probe-target。\n' >&2
    exit 1
fi

anm_packages() { printf '%s\n' gawk tcpdump iproute2 netcat-openbsd; }

anm_install() {
    local src=probe-target/tools dest=/opt/probe-target dir mode name entry
    for dir in "$dest" "$dest/lib"; do
        [[ ! -L $dir ]] || die "拒絕安裝至符號連結：$dir"
        if [[ -e $dir ]]; then
            mode=$(stat -c %a -- "$dir") || die "無法取得目錄權限：$dir"
            if [[ ! -d $dir || ! -O $dir ]] || (( (8#$mode & 0022) != 0 )); then
                die "安裝目錄必須由 root 擁有，且其他使用者不可寫入：$dir"
            fi
        fi
    done
    install -d -o root -g root -m 0755 -- "$dest" "$dest/lib" ||
        die '無法建立 probe-target 安裝目錄。'
    install -o root -g root -m 0644 -- "$src/lib/annotate.awk" "$src/lib/report.awk" "$dest/lib/" ||
        die '無法安裝 probe-target 的 AWK 檔案。'
    install -o root -g root -m 0755 -- "$src/ipwatch" "$src/scanreport" "$dest/" ||
        die '無法安裝 probe-target 指令。'
    # 既有指令用 readlink -f 找相鄰的 lib/，因此在 PATH 中建立連結。
    for name in ipwatch scanreport; do
        entry=/usr/local/bin/$name
        if [[ -e $entry || -L $entry ]]; then
            [[ -L $entry && $(readlink -- "$entry") == "$dest/$name" ]] ||
                die "已存在其他指令，未覆蓋：$entry"
        else
            ln -sT -- "$dest/$name" "$entry" || die "無法建立指令連結：$entry"
        fi
    done
}

anm_service() {
    local changed=0
    cmp -s -- probe-target/tools/scanlog/scanlog.service /etc/systemd/system/scanlog.service || changed=1
    bash probe-target/tools/scanlog/install || die '無法安裝 scanlog。'
    if [[ ! -d /run/systemd/system ]]; then
        warn '未執行 systemd，已安裝 scanlog 單元但未啟動。'
        return
    fi
    systemctl daemon-reload || die '無法重新載入 systemd 設定。'
    if ! awk '
        /^[[:space:]]*SCANLOG_(IFACE|HOST)[[:space:]]*=/ {
            key=$0; sub(/=.*/, "", key); gsub(/[[:space:]]/, "", key)
            value=$0; sub(/^[^=]*=/, "", value); gsub(/[[:space:]"\047]/, "", value)
            settings[key]=value
        }
        END { exit !(settings["SCANLOG_IFACE"] != "" && settings["SCANLOG_HOST"] != "") }
    ' /etc/default/scanlog; then
        warn '請先在 /etc/default/scanlog 設定 SCANLOG_IFACE 與 SCANLOG_HOST，再重跑 --service。'
        return
    fi
    start_systemd_unit scanlog.service "$changed"
    systemctl enable --now scanlog-prune.timer || die '無法啟用 scanlog 清理計時器。'
}

anm_bundle_extra() { :; }
