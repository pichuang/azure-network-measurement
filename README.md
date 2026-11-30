# Azure Network Measurement

This repository contains a collection of tools and scripts to measure network performance in Azure.

## Common Network Detection Tools in Azure

|                      |     ping     |  traceroute  |      mtr     |     fping    |      asn     |    2ping   |  sockperf  |   iperf3   | deadman |
|:--------------------:|:------------:|:------------:|:------------:|:------------:|:------------:|:----------:|:----------:|:----------:|:-------:|
|    Network Latency   | ⛔ Unreliable | ⛔ Unreliable | ⛔ Unreliable | ⛔ Unreliable | ⛔ Unreliable | ✅ Reliable | ✅ Reliable |     N/A    | ⛔ Unreliable |
|  Network Throughput  |      N/A     |      N/A     |      N/A     |      N/A     |      N/A     |     N/A    | ✅ Reliable | ✅ Reliable | N/A |
| Network Connectivity |  ✅ Reliable  |  ✅ Reliable  |  ✅ Reliable  |  ✅ Reliable  |  ✅ Reliable  | ✅ Reliable | ✅ Reliable | ✅ Reliable | ✅ Reliable |
|    Network Routing   |      N/A     |  ✅ Reliable  |  ✅ Reliable  |      N/A     |  ✅ Reliable  |     N/A    |     N/A    |     N/A    | N/A |

## Probe Target Host

讓主機可以被外部 traceroute / mtr / ping 正常探測到終點的設定、驗證方式，以及觀察探測的工具（ipwatch / scanlog / scanreport）：見 [probe-target/README.md](probe-target/README.md)。

## Place

```bash
# Public Routing
find . -type f -print0 | xargs -0 sed -i 's/70.157.24.53/70.157.24.204/g'
# Private Routing
find . -type f -print0 | xargs -0 sed -i 's/10.100.2.38/10.100.2.36/g'
```
