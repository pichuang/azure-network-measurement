#!/bin/bash
set -euo pipefail

install -m 0644 "$(dirname "$0")/2ping.service" /etc/systemd/system/2ping.service
systemctl daemon-reload
systemctl enable --now 2ping.service