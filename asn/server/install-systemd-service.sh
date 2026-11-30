#!/bin/bash
set -euo pipefail

install -m 0644 "$(dirname "$0")/asn.service" /etc/systemd/system/asn.service
systemctl daemon-reload
systemctl enable --now asn.service