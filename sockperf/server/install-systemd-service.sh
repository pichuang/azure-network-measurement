#!/bin/bash
set -euo pipefail

install -m 0644 "$(dirname "$0")/sockperf.service" /etc/systemd/system/sockperf.service
systemctl daemon-reload
systemctl enable --now sockperf.service