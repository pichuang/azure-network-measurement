#!/usr/bin/env bash
# anm-desc: 查詢 IP 的自治系統、BGP 路由與 RPKI 驗證資訊。
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    printf '請從 repo 根目錄執行 sudo ./install.sh asn。\n' >&2
    exit 1
fi

anm_packages() {
    printf '%s\n' ca-certificates curl whois bind9-host mtr-tiny jq ipcalc grepcidr nmap ncat aha
}

anm_asn_verify() {
    local digest
    digest=$(sha256sum -- "$1") || die "無法讀取 asn 檔案：$1"
    [[ ${digest%% *} == dee866df4d5d8ea26784611512d5dc962a1a6dbe33cbb20d9d23e7b492378d75 ]] ||
        die "asn 檔案的 SHA-256 驗證失敗：$1"
}

anm_asn_download() {
    local url=https://raw.githubusercontent.com/nitefood/asn/9384c07a35f5689ab7730c88b391ec47a8f2a11e/asn
    command -v curl >/dev/null || die "下載 asn 需要 curl。"
    curl -fsSL -o "$1" -- "$url" || die "無法下載上游的 asn 腳本。"
    anm_asn_verify "$1"
}

anm_install() (
    local script=asn/.upstream-asn
    if (( ${offline:-0} )); then
        [[ -f $script ]] || die "離線包缺少 asn 腳本，請重新執行 ./install.sh bundle asn。"
        anm_asn_verify "$script"
    else
        script=$(mktemp) || die "無法建立 asn 下載暫存檔。"
        trap 'rm -f -- "$script"' EXIT
        anm_asn_download "$script"
    fi
    install -d -m 0755 -- /usr/local/bin || die "無法建立 /usr/local/bin。"
    install -m 0755 -- "$script" /usr/local/bin/asn || die "無法安裝 asn。"
)

anm_bundle_extra() (
    local script payload=asn/.upstream-asn
    script=$(mktemp) || die "無法建立 asn 打包暫存檔。"
    trap 'rm -f -- "$script"' EXIT
    anm_asn_download "$script"
    mv -f -- "$script" "$payload" || die "無法準備 asn 離線檔案。"
    # 根入口會封裝整個工具資料夾，包含這個下載檔。
    printf '%s\n' "$payload"
)
