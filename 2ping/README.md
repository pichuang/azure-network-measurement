# 2ping

2ping is a bi-directional ping utility. It uses 2 ICMP Echo requests over UDP to measure the round trip time between two hosts. It is useful to measure the latency between two hosts.

## Install

### Ubuntu 22.04 on Azure

```bash
sudo apt update
sudo apt install -y 2ping
```

### macOS

```bash
brew install 2ping
```

## Run a measurement

From the repository root on the Ubuntu server, start the 2ping listener:

```bash
sudo bash 2ping/server/install-systemd-service.sh
```

On the client, set `PUBLIC_TARGET` and `PRIVATE_TARGET` at the top of the client script to your server's addresses. Run the script from the repository root:

```bash
bash 2ping/client/2ping-client-command.sh
```

## Example results

```text
==============
Public Routing
==============
2PING 203.0.113.10 (203.0.113.10): 128 to 512 bytes of data.

--- 203.0.113.10 (203.0.113.10) 2ping statistics ---
1000 pings transmitted, 1000 received, 0% ping loss, time 1s 531ms
0 outbound ping losses (0%), 0 inbound (0%), 0 undetermined (0%)
rtt min/avg/ewma/max/mdev = 0.148/0.203/0.181/3.030/0.099 ms
2000 raw packets transmitted, 1000 received
==============
Private Routing
==============
2PING 10.0.0.10 (10.0.0.10): 128 to 512 bytes of data.

--- 10.0.0.10 (10.0.0.10) 2ping statistics ---
1000 pings transmitted, 1000 received, 0% ping loss, time 1s 513ms
0 outbound ping losses (0%), 0 inbound (0%), 0 undetermined (0%)
rtt min/avg/ewma/max/mdev = 0.094/0.132/0.101/11.358/0.358 ms
2000 raw packets transmitted, 1000 received
```