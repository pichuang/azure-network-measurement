#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"

# Install deadman
./deadman/install-deadman.sh
# Install 2ping
./2ping/install-2ping-ubuntu.sh
./2ping/server/install-systemd-service.sh
# Install asn
./asn/install-asn-ubuntu.sh
./asn/server/install-systemd-service.sh
# Install iperf3
./iperf3/install-iperf3-ubuntu.sh
./iperf3/server/install-systemd-service.sh
# Install sockperf
./sockperf/install-sockperf-ubuntu.sh
./sockperf/server/install-systemd-service.sh