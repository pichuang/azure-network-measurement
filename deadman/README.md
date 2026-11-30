# deadman

[upa/deadman](https://github.com/upa/deadman)

## Install

From the repository root on Ubuntu, run the installer. It installs `hping3` and clones deadman into `deadman/upstream/`.

```bash
sudo apt update
bash deadman/install-deadman.sh
```

Set the probe addresses in `deadman/azure.conf`, then run deadman from its upstream directory:

```bash
cd deadman/upstream
sudo ./deadman ../azure.conf
```
