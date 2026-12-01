#!/usr/bin/env bash
# anm-desc: 從 HTTP 回應查詢客戶端對外的來源 IP 位址。
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    printf '請從 repo 根目錄執行 sudo ./install.sh ifconfig-io。\n' >&2
    exit 1
fi

anm_packages() { printf '%s\n' docker.io docker-compose-v2; }

anm_install() {
    if [[ ! -e ifconfig-io/.env && ! -L ifconfig-io/.env ]]; then
        install -m 0640 -- ifconfig-io/.env.example ifconfig-io/.env ||
            die '無法建立 ifconfig.io 的 .env。'
    fi
    if [[ ! -d /run/systemd/system ]]; then
        warn '未執行 systemd，略過啟用 Docker。若有 image.tar，請在 Docker 啟動後手動載入。'
        return
    fi
    systemctl enable --now docker.service || die '無法啟用 Docker 服務。'
    if [[ -f ifconfig-io/image.tar ]]; then
        docker image load --input ifconfig-io/image.tar || die '無法載入 ifconfig.io 離線映像。'
    fi
}

anm_service() (
    if [[ ! -d /run/systemd/system ]]; then
        warn '未執行 systemd，略過 ifconfig.io 服務。'
        return
    fi
    local directory=$PWD/ifconfig-io unit_file template
    [[ $directory != *[[:cntrl:]]* ]] || die 'ifconfig.io 安裝路徑不可包含控制字元。'
    directory=${directory//%/%%}
    template=$(cat -- ifconfig-io/ifconfig-io.service) || die '無法讀取 ifconfig.io 服務範本。'
    unit_file=$(mktemp) || die '無法建立 ifconfig.io 服務暫存檔。'
    trap 'rm -f -- "$unit_file"' EXIT
    printf '%s\n' "${template//@ANM_TOOL_DIR@/"$directory"}" > "$unit_file" ||
        die '無法寫入 ifconfig.io 服務暫存檔。'
    install_systemd_unit "$unit_file" ifconfig-io.service
)

anm_bundle_extra() {
    [[ -s ifconfig-io/image.tar && -f ifconfig-io/image.tar && ! -L ifconfig-io/image.tar ]] ||
        die '請先從乾淨的 checkout 執行 ./ifconfig-io/prepare-bundle.sh 下載並封存映像。'
    [[ ! -e ifconfig-io/.env && ! -L ifconfig-io/.env ]] ||
        die '離線包會收錄整個工具資料夾；請用沒有 ifconfig-io/.env 的乾淨 checkout 打包。'
    printf '%s\n' ifconfig-io/image.tar
}
