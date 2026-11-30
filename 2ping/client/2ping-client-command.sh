#!/bin/bash

# Replace these example addresses with your own targets.
PUBLIC_TARGET="${PUBLIC_TARGET:-203.0.113.10}"
PRIVATE_TARGET="${PRIVATE_TARGET:-10.0.0.10}"

echo "=============="
echo "Public Routing"
echo "=============="
2ping "$PUBLIC_TARGET" --quiet --adaptive -c 1000 --subtract-peer-host-latency
echo "=============="
echo "Private Routing"
echo "=============="
2ping "$PRIVATE_TARGET" --quiet --adaptive -c 1000 --subtract-peer-host-latency