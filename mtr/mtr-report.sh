#!/bin/bash
set -euo pipefail

# Set your own target address and TCP port.
TARGET="8.8.8.8"
TCP_PORT="53"
REPORT_DIR="$(dirname "$0")/report"

mkdir -p "$REPORT_DIR"
mtr -ztbwrn -c 100 -o "LSDR NBAW VG JMXI" --tcp -P "$TCP_PORT" "$TARGET" > "$REPORT_DIR/mtr-${TARGET}-tcp-${TCP_PORT}-report.txt"
mtr -ztbwr -c 100 -o "LSDR NBAW VG JMXI" "$TARGET" > "$REPORT_DIR/mtr-${TARGET}-icmp-report.txt"