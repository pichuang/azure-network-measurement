#!/usr/bin/env bash
# anm-desc: 持續量測網路延遲與掉包，並在網頁顯示趨勢。
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    printf '請從 repo 根目錄執行 sudo ./install.sh smokeping。\n' >&2
    exit 1
fi

anm_packages() { printf '%s\n' docker.io docker-compose-v2; }

anm_install() {
    (umask 022; mkdir -p -- smokeping/data smokeping/tmp) || die '無法建立 SmokePing 資料目錄。'
    if [[ ! -d /run/systemd/system ]]; then
        warn '未執行 systemd，略過啟用 Docker。若有 image.tar，請在 Docker 啟動後手動載入。'
        return
    fi
    systemctl enable --now docker.service || die '無法啟用 Docker 服務。'
    if [[ -f smokeping/image.tar ]]; then
        docker image load --input smokeping/image.tar || die '無法載入 SmokePing 離線映像。'
    fi
}

anm_service() (
    if [[ ! -d /run/systemd/system ]]; then
        warn '未執行 systemd，略過 SmokePing 服務。'
        return
    fi
    local directory=$PWD/smokeping unit_file template
    [[ $directory != *[[:cntrl:]]* ]] || die 'SmokePing 安裝路徑不可包含控制字元。'
    directory=${directory//%/%%}
    template=$(cat -- smokeping/smokeping.service) || die '無法讀取 SmokePing 服務範本。'
    unit_file=$(mktemp) || die '無法建立 SmokePing 服務暫存檔。'
    trap 'rm -f -- "$unit_file"' EXIT
    printf '%s\n' "${template//@ANM_TOOL_DIR@/"$directory"}" > "$unit_file" ||
        die '無法寫入 SmokePing 服務暫存檔。'
    install_systemd_unit "$unit_file" smokeping.service
)

anm_bundle_extra() {
    [[ -s smokeping/image.tar && -f smokeping/image.tar && ! -L smokeping/image.tar ]] ||
        die '請先從乾淨的 checkout 執行 ./smokeping/prepare-bundle.sh 下載並封存映像。'
    [[ ! -e smokeping/.env && ! -L smokeping/.env ]] ||
        die '離線包會收錄整個工具資料夾；請用沒有 smokeping/.env 的乾淨 checkout 打包。'
    printf '%s\n' smokeping/image.tar
}
