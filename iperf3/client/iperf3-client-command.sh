#!/bin/bash

# Replace these example addresses with your own targets.
PUBLIC_TARGET="${PUBLIC_TARGET:-203.0.113.10}"
PRIVATE_TARGET="${PRIVATE_TARGET:-10.0.0.10}"

echo "=============="
echo "Public Routing"
echo "=============="
iperf3 --client "$PUBLIC_TARGET" --time 30 --interval 1 --omit 1 --bidir --parallel 32
# or
# iperf3 --client "$PUBLIC_TARGET" --time 30 --interval 1 --omit 1 --parallel 32
# iperf3 --client "$PUBLIC_TARGET" --time 30 --interval 1 --reverse --omit 1 --parallel 32
# or testing jitter
# iperf3 --client "$PUBLIC_TARGET" --time 30 --interval 1 --omit 1 --bidir --parallel 32 --udp

echo "=============="
echo "Private Routing"
echo "=============="
iperf3 --client "$PRIVATE_TARGET" --time 30 --interval 1 --omit 1 --bidir --parallel 32
# or
# iperf3 --client "$PRIVATE_TARGET" --time 30 --interval 1 --omit 1 --parallel 32
# iperf3 --client "$PRIVATE_TARGET" --time 30 --interval 1 --reverse --omit 1 --parallel 32
