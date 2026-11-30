#!/bin/bash
set -euo pipefail

apt -y install curl whois bind9-host mtr-tiny jq ipcalc grepcidr nmap ncat aha

download="$(mktemp)"
trap 'rm -f -- "$download"' EXIT
curl -fsSL "https://raw.githubusercontent.com/nitefood/asn/master/asn" -o "$download"
install -m 0755 "$download" /usr/local/bin/asn