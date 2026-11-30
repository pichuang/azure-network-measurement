#!/bin/bash
set -euo pipefail

sudo apt install -y hping3
git clone https://github.com/upa/deadman "$(dirname "$0")/upstream"
