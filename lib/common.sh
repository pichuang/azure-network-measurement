#!/usr/bin/env bash
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    set -euo pipefail
fi

_anm_common_source=${BASH_SOURCE[0]}
if [[ $_anm_common_source != /* ]]; then
    _anm_common_source=$PWD/$_anm_common_source
fi

log() { printf '%s\n' "$*" >&2; }
warn() { log "警告：$*"; }
die() { log "錯誤：$*"; exit 1; }

require_root() {
    (( EUID == 0 )) || die "安裝需要 root 權限，請用 sudo 執行。"
}

check_ubuntu() (
    if [[ ${ANM_SKIP_OS_CHECK:-} == 1 ]]; then
        warn "已略過 Ubuntu 版本檢查。"
        return
    fi

    [[ -r /etc/os-release ]] || die "找不到 /etc/os-release，無法確認 Ubuntu 版本。"
    unset ID VERSION_ID
    # shellcheck source=/dev/null
    source /etc/os-release
    case "${ID:-}:${VERSION_ID:-}" in
        ubuntu:22.04|ubuntu:24.04) ;;
        *) die "僅支援 Ubuntu 22.04 或 24.04，目前為 ${ID:-未知} ${VERSION_ID:-未知}。" ;;
    esac
)

packages_installed() {
    local package status
    for package in "$@"; do
        status=$(dpkg-query -W -f='${Status}' -- "$package" 2>/dev/null) || return 1
        [[ $status == *' ok installed' ]] || return 1
    done
}

apt_install() {
    if packages_installed "$@"; then
        return
    fi
    if [[ ${anm_apt_updated:-0} == 0 ]]; then
        apt-get -o APT::Update::Error-Mode=any update || die "無法更新 APT 套件索引。"
        anm_apt_updated=1
    fi
    DEBIAN_FRONTEND=noninteractive apt-get install -y -- "$@" || die "無法安裝套件：$*"
}

offline_install() (
    local bundle=$1 cache
    [[ -d $bundle/debs ]] || die "找不到 debs/，請解開離線安裝包後再執行。"
    bundle=$(cd -- "$bundle" && pwd -P)
    shopt -s nullglob
    local debs=("$bundle"/debs/*.deb)
    if (( ${#debs[@]} > 0 )); then
        # APT 在 --no-download 時仍要求套件已在快取中。
        cache=$(mktemp -d)
        trap 'rm -rf -- "$cache"' EXIT
        ln -s -- "${debs[@]}" "$cache/"
        DEBIAN_FRONTEND=noninteractive apt-get -o "Dir::Cache::archives=$cache" \
            install -y --no-download -- "${debs[@]}" ||
            die "無法從 debs/ 安裝套件；請確認離線包符合目標 Ubuntu 版本和架構。"
    fi
)

install_systemd_unit() {
    local source_file=$1 unit=$2 destination=/etc/systemd/system/$2 changed=0
    if ! cmp -s -- "$source_file" "$destination"; then
        install -m 0644 -- "$source_file" "$destination" || die "無法複製 $unit。"
        systemctl daemon-reload || die "無法重新載入 systemd 設定。"
        changed=1
    fi
    start_systemd_unit "$unit" "$changed"
}

start_systemd_unit() {
    local unit=$1 changed=$2
    local -a start=(enable --now)
    if [[ $changed == 1 ]]; then
        systemctl enable "$unit" || die "無法啟用 $unit。"
        start=(restart)
    fi
    if ! systemctl "${start[@]}" "$unit" || ! systemctl is-active --quiet "$unit"; then
        journalctl -u "$unit" -n 30 --no-pager || warn "無法讀取 $unit 的日誌。"
        die "$unit 未能啟動。"
    fi
}

bundle_compose_image() {
    local compose=$1 arch=$2 archive=$3 engine image platform
    if command -v docker >/dev/null; then
        engine=docker
    elif command -v podman >/dev/null; then
        engine=podman
    else
        die "封存 Compose 映像需要 Docker 或 Podman，以及 Compose。"
    fi
    image=$("$engine" compose -f "$compose" config --no-env-resolution --images) ||
        die "無法取得 $compose 的映像名稱。"
    "$engine" pull --platform "linux/$arch" "$image" || die "無法下載 $image（linux/$arch）。"
    platform=$("$engine" image inspect --format '{{.Os}}/{{.Architecture}}' "$image") ||
        die "無法確認 $image 的架構。"
    [[ $platform == "linux/$arch" ]] || die "映像架構為 $platform，預期 linux/$arch。"
    rm -f -- "$archive" || die "無法清除暫存區舊映像：$archive"
    "$engine" image save --output "$archive" "$image" || die "無法封存 $image。"
    log "已封存 $image（$platform）。"
}

repo_root() {
    (cd -- "$(dirname -- "$_anm_common_source")/.." && pwd -P)
}
