#!/usr/bin/env bash
set -euo pipefail

dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
# shellcheck source=lib/common.sh
source "$dir/../lib/common.sh"

arch=${1:-amd64}
[[ $# -le 1 && ( $arch == amd64 || $arch == arm64 ) ]] ||
    die '用法：./smokeping/prepare-bundle.sh [amd64|arm64]'
image=$(docker compose -f "$dir/compose.yaml" config --images) ||
    die '無法取得 SmokePing 的 Compose 映像名稱。'
docker pull --platform "linux/$arch" "$image" || die "無法下載 $image（linux/$arch）。"
platform=$(docker image inspect --format '{{.Os}}/{{.Architecture}}' "$image") ||
    die "無法確認 $image 的架構。"
[[ $platform == "linux/$arch" ]] || die "映像架構為 $platform，預期 linux/$arch。"

archive=$(mktemp "$dir/.image.tar.XXXXXXXX") || die '無法建立暫存映像 tar。'
trap 'rm -f -- "$archive"' EXIT
docker image save --output "$archive" "$image" || die "無法封存 $image。"
mv -f -- "$archive" "$dir/image.tar" || die '無法寫入 SmokePing 的 image.tar。'
log "已封存 $image（$platform）：$dir/image.tar"
