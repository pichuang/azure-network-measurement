# asn

[nitefood/asn](https://github.com/nitefood/asn)

ASN / RPKI validity / BGP stats / IPv4v6 / Prefix / ASPath / Organization / IP reputation / IP geolocation / IP fingerprinting / Network recon / lookup tool / Web traceroute server.

## Set the lookup target

After you [install asn](#install), replace `TARGET` with the IP address you want to look up.

```bash
TARGET=203.0.113.10
asn "$TARGET"
```

## Install

From the repository root on Ubuntu, run the installer. It downloads `asn` to a temporary file and installs `/usr/local/bin/asn` with mode `0755` only if `curl -fsSL` succeeds.

```bash
sudo bash asn/install-asn-ubuntu.sh
```
