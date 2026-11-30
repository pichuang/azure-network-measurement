#!/bin/bash
set -euo pipefail

install -m 0644 "$(dirname "$0")/iperf3.service" /etc/systemd/system/iperf3.service
systemctl daemon-reload
systemctl enable --now iperf3.service