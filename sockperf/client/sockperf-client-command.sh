#!/bin/bash

# Replace these example addresses with your own targets.
PUBLIC_TARGET="${PUBLIC_TARGET:-203.0.113.10}"
PRIVATE_TARGET="${PRIVATE_TARGET:-10.0.0.10}"

echo "=============="
echo "Public Routing"
echo "=============="
sockperf ping-pong -i "$PUBLIC_TARGET" --tcp --time 30 --msg-size 1500 --mps=max --full-rtt

echo "==============="
echo "Private Routing"
echo "==============="
sockperf ping-pong -i "$PRIVATE_TARGET" --tcp --time 30 --msg-size 1500 --mps=max --full-rtt