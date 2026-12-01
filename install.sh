#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'EOF'
用法：
  ./install.sh list                         列出可用工具
  sudo ./install.sh <tool> [--service] [--offline]
  sudo ./install.sh all [--service]          依序安裝所有工具
  ./install.sh bundle <tool> [--ubuntu 22.04|24.04] [--arch amd64|arm64] [--out DIR]
  ./install.sh --help                       顯示本說明

參數：
  --service  安裝並啟動工具提供的 systemd 服務
  --offline  只用解開的離線包安裝，不連網下載
  --ubuntu   離線包的 Ubuntu 版本，預設 24.04
  --arch     離線包的架構，預設 amd64
  --out      離線包的輸出資料夾，預設 ./dist/

範例：
  ./install.sh list
  sudo ./install.sh iperf3 --service
  ./install.sh bundle iperf3 --ubuntu 24.04 --arch amd64
  sudo ./install.sh iperf3 --offline
EOF
}

bootstrap() {
    if (( EUID != 0 )); then
        printf '錯誤：遠端安裝需要 root 權限，請用 sudo bash 執行。\n' >&2
        exit 1
    fi

    local arg
    for arg in "$@"; do
        if [[ $arg == --offline ]]; then
            printf '錯誤：請先解開含有 debs/ 的離線安裝包，再執行 ./install.sh。\n' >&2
            exit 1
        fi
    done

    local -a deps=()
    if ! command -v curl >/dev/null && ! command -v wget >/dev/null; then
        deps+=(curl ca-certificates)
    fi
    if ! command -v tar >/dev/null; then
        deps+=(tar)
    fi
    if [[ -n ${deps[0]:-} ]]; then
        apt-get -o APT::Update::Error-Mode=any update
        DEBIAN_FRONTEND=noninteractive apt-get install -y -- "${deps[@]}"
        export anm_apt_updated=1
    fi

    local destination=/opt/azure-network-measurement scratch
    local url="${ANM_BASE_URL:-https://github.com/pichuang/azure-network-measurement/archive}/${ANM_REF:-main}.tar.gz"
    mkdir -p -- /opt
    scratch=$(mktemp -d /opt/.anm.XXXXXXXX)
    trap 'rm -rf -- "$scratch"' EXIT
    if command -v curl >/dev/null; then
        curl -fsSL -o "$scratch/repo.tar.gz" -- "$url"
    else
        wget -qO "$scratch/repo.tar.gz" -- "$url" || {
            printf '錯誤：無法下載安裝封存檔：%s\n' "$url" >&2
            exit 1
        }
    fi
    mkdir -- "$scratch/repo"
    tar -xzf "$scratch/repo.tar.gz" -C "$scratch/repo" --strip-components=1 --no-same-owner
    if [[ ! -x $scratch/repo/install.sh || ! -f $scratch/repo/lib/common.sh ]]; then
        printf '錯誤：下載的封存檔缺少可執行的 install.sh 或 lib/common.sh。\n' >&2
        exit 1
    fi

    if [[ -e $destination || -L $destination ]]; then
        if [[ -L $destination || ! -f $destination/lib/common.sh || ! -x $destination/install.sh ]]; then
            printf '錯誤：%s 不是既有的安裝目錄，未覆蓋。\n' "$destination" >&2
            exit 1
        fi
        mv -- "$destination" "$scratch/previous"
    fi
    if ! mv -T -- "$scratch/repo" "$destination"; then
        if [[ -d $scratch/previous ]]; then
            mv -T -- "$scratch/previous" "$destination" || trap - EXIT
        fi
        printf '錯誤：無法更新安裝目錄；暫存位置：%s\n' "$scratch" >&2
        exit 1
    fi
    rm -rf -- "$scratch"
    trap - EXIT
    exec "$destination/install.sh" "$@"
}

tool_scripts() {
    local script
    for script in "$root"/*/install.sh; do
        if [[ -f $script ]]; then
            printf '%s\n' "$script"
        fi
    done
}

list_tools() {
    local script description
    while IFS= read -r script; do
        description=$(sed -n -e 's/^# anm-desc: //p' -e '20q' "$script")
        printf '%s\t%s\n' "$(basename -- "$(dirname -- "$script")")" "${description:-未提供說明}"
    done < <(tool_scripts)
}

load_tool() {
    local tool=$1 hook lines package
    [[ $tool =~ ^[a-z0-9][a-z0-9_-]*$ && -f $root/$tool/install.sh ]] ||
        die "找不到工具「$tool」，請用 ./install.sh list 查詢。"
    unset -f anm_packages anm_install anm_service anm_bundle_extra anm_bundle_prepare anm_arches
    # shellcheck source=/dev/null
    source "$root/$tool/install.sh"
    for hook in anm_packages anm_install; do
        declare -F "$hook" >/dev/null || die "$tool/install.sh 未定義 $hook。"
    done

    tool_packages=()
    lines=$(cd -- "$root" && anm_packages)
    while IFS= read -r package; do
        [[ -n $package ]] || continue
        [[ $package =~ ^[a-z0-9][a-z0-9+.-]*(:[a-z0-9][a-z0-9-]*)?$ ]] ||
            die "$tool 宣告的套件名稱無效：$package"
        tool_packages+=("$package")
    done <<< "$lines"
}

check_tool_arch() {
    local tool=$1 arch=$2 lines supported matched=0
    local -a arches=()
    if declare -F anm_arches >/dev/null; then
        lines=$(cd -- "$root" && anm_arches) || die "無法取得 $tool 支援的架構。"
    else
        lines=$'amd64\narm64'
    fi
    while IFS= read -r supported; do
        case "$supported" in
            amd64|arm64) ;;
            *) die "$tool 宣告的架構無效：${supported:-空白}" ;;
        esac
        arches+=("$supported")
        if [[ $supported == "$arch" ]]; then
            matched=1
        fi
    done <<< "$lines"
    (( matched )) || die "$tool 僅支援 ${arches[*]}，不支援 $arch。"
}

install_tool() {
    local tool=$1 arch
    load_tool "$tool"
    arch=$(dpkg --print-architecture) || die "無法確認主機架構。"
    check_tool_arch "$tool" "$arch"
    if [[ $ANM_OFFLINE == 1 ]]; then
        offline_install "$root"
        if [[ -n ${tool_packages[0]:-} ]]; then
            packages_installed "${tool_packages[@]}" || die "離線安裝包缺少 $tool 所需的套件。"
        fi
    elif [[ -n ${tool_packages[0]:-} ]]; then
        apt_install "${tool_packages[@]}"
    fi
    (
        cd -- "$root"
        anm_install
        if (( service )); then
            if declare -F anm_service >/dev/null; then
                anm_service
            else
                warn "$tool 未提供 systemd 服務，已略過。"
            fi
        fi
    )
    log "已安裝 $tool。"
}

bundle_tool() (
    local tool=$1 ubuntu=24.04 arch=amd64 out=./dist
    local arg engine lines path top scratch archive
    shift
    while (( $# )); do
        arg=$1
        case "$arg" in
            --ubuntu|--arch|--out)
                [[ -n ${2:-} && $2 != --* ]] || die "$arg 需要指定值。"
                case "$arg" in
                    --ubuntu) ubuntu=$2 ;;
                    --arch) arch=$2 ;;
                    --out) out=$2 ;;
                esac
                shift 2 ;;
            *) die "未知的打包參數：$arg" ;;
        esac
    done
    [[ $ubuntu == 22.04 || $ubuntu == 24.04 ]] || die "--ubuntu 僅接受 22.04 或 24.04。"
    [[ $arch == amd64 || $arch == arm64 ]] || die "--arch 僅接受 amd64 或 arm64。"
    load_tool "$tool"
    check_tool_arch "$tool" "$arch"
    [[ ! -e $root/$tool/.env && ! -L $root/$tool/.env ]] ||
        die "離線包不可包含 $tool/.env，請用沒有此檔案的乾淨 checkout 打包。"

    local -a files=(install.sh lib "$tool")
    lines=
    if declare -F anm_bundle_extra >/dev/null; then
        lines=$(cd -- "$root" && anm_bundle_extra) || die "無法取得 $tool 的額外打包路徑。"
    fi
    while IFS= read -r path; do
        [[ -n $path ]] || continue
        case "/$path/" in
            *//*|*/./*|*/../*|*/.git/*|/debs/*) die "無效的離線包路徑：$path" ;;
        esac
        top=${path%%/*}
        case "$top" in
            install.sh|lib|"$tool") continue ;;
        esac
        [[ ! -f $root/$top/install.sh ]] || die "離線包不可包含其他工具：$top"
        [[ -e $root/$path ]] || die "找不到離線包所需的檔案：$path"
        files+=("$path")
    done <<< "$lines"

    mkdir -p -- "$out"
    out=$(cd -- "$out" && pwd -P)
    scratch=$(mktemp -d "$out/.bundle-tmp.XXXXXXXX")
    trap 'rm -rf -- "$scratch"' EXIT
    mkdir -p -- "$scratch/root/debs"
    COPYFILE_DISABLE=1 tar --no-acls --no-xattrs -C "$root" --exclude=.git --exclude=.env -cf - -- "${files[@]}" |
        tar -C "$scratch/root" -xf -

    # 選用：從 repo 根目錄呼叫 anm_bundle_prepare <ubuntu> <arch> <workdir>。
    # workdir 是與 repo 同結構的 $scratch/root；只可寫入 <workdir>/<tool>/，
    # 不可改動 repo。該工具資料夾（含 hook 產物）及額外路徑會一併封裝。
    if declare -F anm_bundle_prepare >/dev/null; then
        (cd -- "$root" && anm_bundle_prepare "$ubuntu" "$arch" "$scratch/root") ||
            die "無法準備 $tool 的離線檔案。"
    fi

    if [[ -n ${tool_packages[0]:-} ]]; then
        if command -v podman >/dev/null; then
            engine=podman
        elif command -v docker >/dev/null; then
            engine=docker
        else
            die "打包需要 Podman 或 Docker，請先安裝其中之一。"
        fi
        "$engine" run --rm --platform "linux/$arch" -v "$scratch/root:/bundle:Z" \
            "ubuntu:$ubuntu" bash /bundle/lib/bundle-download.sh "${tool_packages[@]}" ||
            die "無法準備 Ubuntu $ubuntu ($arch) 的離線套件。"
    fi

    archive="anm-$tool-ubuntu$ubuntu-$arch.tar.gz"
    COPYFILE_DISABLE=1 tar --no-acls --no-xattrs -C "$scratch/root" \
        -czf "$scratch/$archive" -- "${files[@]}" debs
    mv -f -- "$scratch/$archive" "$out/$archive"
    log "已建立離線安裝包：$out/$archive"
)

case "${1:-}" in
    --help|-h) usage; exit 0 ;;
    '') usage >&2; exit 1 ;;
esac

entry=${BASH_SOURCE[0]:-}
if [[ -n $entry ]]; then
    entry_dir=$(cd -- "$(dirname -- "$entry")" && pwd -P)
fi
if [[ -z $entry || ! -f $entry_dir/lib/common.sh ]]; then
    bootstrap "$@"
fi
# shellcheck source=lib/common.sh
source "$entry_dir/lib/common.sh"
root=$(repo_root)

command_name=$1
shift
case "$command_name" in
    list)
        (( $# == 0 )) || die "list 不接受參數：$*"
        list_tools ;;
    bundle)
        (( $# > 0 )) || die "bundle 需要指定工具，請用 ./install.sh list 查詢。"
        bundle_tool "$@" ;;
    *)
        service=0
        export ANM_OFFLINE=0
        for arg in "$@"; do
            case "$arg" in
                --service) service=1 ;;
                --offline)
                    [[ $command_name != all ]] || die "all 不支援 --offline，請指定單一工具。"
                    ANM_OFFLINE=1 ;;
                *) die "未知的安裝參數：$arg" ;;
            esac
        done
        if [[ $command_name == all ]]; then
            require_root
            check_ubuntu
            while IFS= read -r script; do
                install_tool "$(basename -- "$(dirname -- "$script")")"
            done < <(tool_scripts)
        else
            [[ $command_name != -* ]] || die "未知的參數：$command_name"
            [[ $ANM_OFFLINE == 0 || -d $root/debs ]] ||
                die "找不到 debs/，請解開離線安裝包後再執行。"
            require_root
            check_ubuntu
            install_tool "$command_name"
        fi ;;
esac
