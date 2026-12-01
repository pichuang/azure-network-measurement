#!/usr/bin/env bash
# anm-desc: 即時觀察多個目標的 ICMP 或 TCP 回應與掉包。
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    printf '請從 repo 根目錄執行 sudo ./install.sh deadman。\n' >&2
    exit 1
fi

anm_packages() { printf '%s\n' ca-certificates curl python3 iputils-ping hping3; }

anm_deadman_verify() {
    local digest
    digest=$(sha256sum -- "$1") || die "無法讀取 deadman 封存檔：$1"
    [[ ${digest%% *} == 838fe5ec09a65c4d52af6b23f598f294d085e2304757790f612c0e429b7c8761 ]] ||
        die "deadman 封存檔的 SHA-256 驗證失敗：$1"
}

anm_deadman_download() {
    local url=https://codeload.github.com/upa/deadman/tar.gz/4746fd6aae3625b44e19cb3cac566e0544c04dc9
    command -v curl >/dev/null || die "下載 deadman 需要 curl。"
    curl -fsSL -o "$1" -- "$url" || die "無法下載上游的 deadman 原始碼。"
    anm_deadman_verify "$1"
}

anm_install() (
    local archive=deadman/.upstream.tar.gz destination=/opt/anm-deadman
    if (( ${offline:-0} )); then
        [[ -f $archive ]] || die "離線包缺少 deadman 原始碼，請重新執行 ./install.sh bundle deadman。"
        anm_deadman_verify "$archive"
    else
        archive=$(mktemp) || die "無法建立 deadman 下載暫存檔。"
        trap 'rm -f -- "$archive"' EXIT
        anm_deadman_download "$archive"
    fi

    [[ ! -L $destination ]] || die "$destination 是符號連結，未覆蓋。"
    install -d -m 0755 -- "$destination" /usr/local/bin || die "無法建立 deadman 安裝目錄。"
    tar -xzf "$archive" -C "$destination" --strip-components=1 --no-same-owner ||
        die "無法解開 deadman 原始碼。"
    [[ -x $destination/deadman ]] || die "deadman 原始碼缺少可執行檔。"
    ln -sfnT -- "$destination/deadman" /usr/local/bin/deadman || die "無法建立 deadman 執行入口。"
)

anm_bundle_extra() (
    local archive payload=deadman/.upstream.tar.gz
    archive=$(mktemp) || die "無法建立 deadman 打包暫存檔。"
    trap 'rm -f -- "$archive"' EXIT
    anm_deadman_download "$archive"
    mv -f -- "$archive" "$payload" || die "無法準備 deadman 離線檔案。"
    # 根入口會封裝整個工具資料夾，包含這個下載檔。
    printf '%s\n' "$payload"
)
