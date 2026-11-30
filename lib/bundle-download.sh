#!/usr/bin/env bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
# Ubuntu 容器的 APT 清理掛鉤會刪除下載的套件。
rm -f -- /etc/apt/apt.conf.d/docker-clean
apt-get -o APT::Update::Error-Mode=any update
apt-get install --download-only -y -- "$@"

shopt -s nullglob
debs=(/var/cache/apt/archives/*.deb)
if (( ${#debs[@]} > 0 )); then
    install -m 0644 -- "${debs[@]}" /bundle/debs/
fi
