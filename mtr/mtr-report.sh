#!/bin/bash
set -euo pipefail

IP="8.8.8.8"
TCP_PORT="53"
REPORT_DIR="$(dirname "$0")/report"

mkdir -p "$REPORT_DIR"
mtr -ztbwrn -c 100 -o "LSDR NBAW VG JMXI" --tcp -P "$TCP_PORT" "$IP" > "$REPORT_DIR/mtr-${IP}-tcp-${TCP_PORT}-report.txt"
mtr -ztbwr -c 100 -o "LSDR NBAW VG JMXI" "$IP" > "$REPORT_DIR/mtr-${IP}-icmp-report.txt"