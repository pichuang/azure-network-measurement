# Azure Network Measurement

This repository contains a collection of tools and scripts to measure network performance in Azure.

## 安裝方式總覽

根目錄的 `install.sh` 目前支援 iperf3；執行 `./install.sh list` 可查看已接入的工具。Ubuntu 安裝支援 22.04 和 24.04。

| 方式 | 指令與用途 |
| --- | --- |
| Ubuntu 直接安裝 | 在 repo 根目錄執行 `sudo ./install.sh iperf3`，安裝量測指令。 |
| 加裝常駐服務 | 在伺服器執行 `sudo ./install.sh iperf3 --service`，安裝並啟動 systemd 服務。 |
| 遠端安裝 | 執行 `curl -fsSL https://raw.githubusercontent.com/pichuang/azure-network-measurement/main/install.sh \| sudo bash -s -- iperf3`，不必先複製 repo。 |
| 離線安裝 | 有網路時執行 `./install.sh bundle iperf3 --ubuntu 24.04`；目標主機解開離線包後執行 `sudo ./install.sh iperf3 --offline`。 |
| Docker | 映像會在 M3 發布，目前尚未可用。預期指令與其他安裝細節見 [iperf3 使用指南](iperf3/README.md#安裝方式)。 |

舊的來源 IP 設定腳本已移除。用 iperf3 量測時，直接以 `TARGET` 指定伺服器位址。

## Common Network Detection Tools in Azure

|                      |     ping     |  traceroute  |      mtr     |     fping    |      asn     |    2ping   |  sockperf  |   iperf3   | deadman |
|:--------------------:|:------------:|:------------:|:------------:|:------------:|:------------:|:----------:|:----------:|:----------:|:-------:|
|    Network Latency   | ⛔ Unreliable | ⛔ Unreliable | ⛔ Unreliable | ⛔ Unreliable | ⛔ Unreliable | ✅ Reliable | ✅ Reliable |     N/A    | ⛔ Unreliable |
|  Network Throughput  |      N/A     |      N/A     |      N/A     |      N/A     |      N/A     |     N/A    | ✅ Reliable | ✅ Reliable | N/A |
| Network Connectivity |  ✅ Reliable  |  ✅ Reliable  |  ✅ Reliable  |  ✅ Reliable  |  ✅ Reliable  | ✅ Reliable | ✅ Reliable | ✅ Reliable | ✅ Reliable |
|    Network Routing   |      N/A     |  ✅ Reliable  |  ✅ Reliable  |      N/A     |  ✅ Reliable  |     N/A    |     N/A    |     N/A    | N/A |

## Probe Target Host

讓主機可以被外部 traceroute / mtr / ping 正常探測到終點的設定、驗證方式，以及觀察探測的工具（ipwatch / scanlog / scanreport）：見 [probe-target/README.md](probe-target/README.md)。

## Configure targets

Replace the example addresses with your own targets in the settings near the top of each file.

| Tool | Where to set the target |
| --- | --- |
| 2ping | `PUBLIC_TARGET` and `PRIVATE_TARGET` in [`2ping/client/2ping-client-command.sh`](2ping/client/2ping-client-command.sh) |
| [iperf3](iperf3/README.md) | Set `TARGET` when running `iperf3/run.sh`. |
| sockperf | `PUBLIC_TARGET` and `PRIVATE_TARGET` in [`sockperf/client/sockperf-client-command.sh`](sockperf/client/sockperf-client-command.sh) |
| mtr | `DEFAULT_TARGET` in [`mtr/mtr-adhoc.sh`](mtr/mtr-adhoc.sh); `TARGET` and `TCP_PORT` in [`mtr/mtr-report.sh`](mtr/mtr-report.sh) |
| deadman | Probe addresses in [`deadman/azure.conf`](deadman/azure.conf) |
| asn | `TARGET` in [`asn/README.md`](asn/README.md#set-the-lookup-target) |
| [SmokePing](smokeping/README.md) | `host` entries in [`smokeping/config/Targets`](smokeping/config/Targets) |
| tc | `DEV` and the ping target in [`tc/README.md`](tc/README.md) |
| [ifconfig.io](ifconfig-io/README.md) | No probe target. Set `HOSTNAME` in [`ifconfig-io/.env`](ifconfig-io/.env) if needed. |

### Set source IP environment variables

From the repository root in Bash, source the script to export `SOURCE_PRIVATE_IP` and `SOURCE_PUBLIC_IP` in the current shell:

```bash
source ./update-source-ip.sh --public-source-ip 203.0.113.1
```

Use `--private-source-ip` and `--public-source-ip` to override either value. If you omit an option, the script keeps its existing nonempty variable or uses the example default. These variables don't change your network interfaces, routes, or probe targets. Running the script with `bash` instead of `source` only prints the values; it can't export them to your current shell.

## Quick start

On Ubuntu with Git installed, run an interactive `mtr` measurement to Google Public DNS. Replace `8.8.8.8` with your own target if needed.

```bash
git clone https://github.com/pichuang/azure-network-measurement.git
cd azure-network-measurement
sudo apt update
sudo apt install -y mtr
bash mtr/mtr-adhoc.sh 8.8.8.8
```

`mtr` shows packet loss and round-trip times at each hop. Press `q` to quit. See the [mtr guide](mtr/README.md) to save a report.
