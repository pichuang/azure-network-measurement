# iperf3

## Install

On the Ubuntu server and client, install `iperf3`:

```bash
sudo apt install -y iperf3
```

## Run a measurement

From the repository root on the server, start the listener on TCP port 5201:

```bash
sudo bash iperf3/server/install-systemd-service.sh
```

On the client, set `PUBLIC_TARGET` and `PRIVATE_TARGET` at the top of the script to your server's addresses. From the repository root, run the bidirectional throughput test:

```bash
bash iperf3/client/iperf3-client-command.sh
```

## Example results

```text
==============
Public Routing
==============
Connecting to host 203.0.113.10, port 5201
[  5] local 10.0.0.12 port 51338 connected to 203.0.113.10 port 5201
[  7] local 10.0.0.12 port 51346 connected to 203.0.113.10 port 5201
- - - - - - - - - - - - - - - - - - - - - - - - -
[ ID][Role] Interval           Transfer     Bitrate         Retr
[  5][TX-C]   0.00-30.00  sec  39.5 GBytes  11.3 Gbits/sec  19557             sender
[  5][TX-C]   0.00-30.03  sec  39.5 GBytes  11.3 Gbits/sec                  receiver
[  7][RX-C]   0.00-30.00  sec  41.4 GBytes  11.8 Gbits/sec  32488             sender
[  7][RX-C]   0.00-30.03  sec  41.3 GBytes  11.8 Gbits/sec                  receiver

==============
Private Routing
==============
Connecting to host 10.0.0.10, port 5201
[  5] local 10.0.0.12 port 55790 connected to 10.0.0.10 port 5201
[  7] local 10.0.0.12 port 55802 connected to 10.0.0.10 port 5201
- - - - - - - - - - - - - - - - - - - - - - - - -
[ ID][Role] Interval           Transfer     Bitrate         Retr
[  5][TX-C]   0.00-30.00  sec  35.9 GBytes  10.3 Gbits/sec  28009             sender
[  5][TX-C]   0.00-30.04  sec  35.9 GBytes  10.3 Gbits/sec                  receiver
[  7][RX-C]   0.00-30.00  sec  40.9 GBytes  11.7 Gbits/sec  42025             sender
[  7][RX-C]   0.00-30.04  sec  40.8 GBytes  11.7 Gbits/sec                  receiver
```
