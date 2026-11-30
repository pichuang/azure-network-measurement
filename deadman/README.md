# deadman

[upa/deadman](https://github.com/upa/deadman)

## Set probe targets

Replace the example on-premises and Azure addresses in [`azure.conf`](azure.conf) with your own addresses. Keep only the probes that apply to your network. To run just the DNS checks, keep the DNS probe rows and comment out the other probes.

## Install

From the repository root on Ubuntu, run the installer. It installs `hping3` and clones deadman into `deadman/upstream/`.

```bash
sudo apt update
bash deadman/install-deadman.sh
```

From the repository root, run deadman from its upstream directory:

```bash
cd deadman/upstream
sudo ./deadman ../azure.conf
```
