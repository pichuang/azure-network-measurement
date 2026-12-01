#!/usr/bin/env bash
set -euo pipefail

dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
# shellcheck source=lib/common.sh
source "$dir/../lib/common.sh"

[[ $# -le 1 && ${1:-amd64} == amd64 ]] ||
    die '用法：./ifconfig-io/prepare-bundle.sh [amd64]；上游只提供 amd64 映像。'
image=$(docker compose -f "$dir/compose.yaml" config --no-env-resolution --images) ||
    die '無法取得 ifconfig.io 的 Compose 映像名稱。'
docker pull --platform linux/amd64 "$image" || die "無法下載 $image（linux/amd64）。"
platform=$(docker image inspect --format '{{.Os}}/{{.Architecture}}' "$image") ||
    die "無法確認 $image 的架構。"
[[ $platform == linux/amd64 ]] || die "映像架構為 $platform，預期 linux/amd64。"

archive=$(mktemp "$dir/.image.tar.XXXXXXXX") || die '無法建立暫存映像 tar。'
trap 'rm -f -- "$archive"' EXIT
docker image save --output "$archive" "$image" || die "無法封存 $image。"
mv -f -- "$archive" "$dir/image.tar" || die '無法寫入 ifconfig.io 的 image.tar。'
log "已封存 $image（$platform）：$dir/image.tar"
