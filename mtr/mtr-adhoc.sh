#!/bin/bash
#
# Usage: ./mtr-adhoc.sh [IP]
#

# Set your own default target, or pass an IP address as the first argument.
DEFAULT_TARGET="168.95.1.1"
TARGET="${1:-$DEFAULT_TARGET}"

sudo mtr -zb -o "LSDR BWV JM" "$TARGET"

# Or use the following command to enable TCP mode
# sudo mtr -zb -o "LSDR NBAW VG JMXI" --tcp -P 53 "$TARGET"