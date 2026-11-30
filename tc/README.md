# tc

## Set the interface and target

Run these examples on a Linux test host. Set `DEV` to your own network interface and `TARGET` to your own ping target, or keep the public DNS address for this example. Each `netem` command changes outbound traffic on `DEV`.

```bash
DEV=eth0
TARGET=8.8.8.8
```

## Remove the root qdisc

This command deletes only the root qdisc on `DEV` and its attached rules. It doesn't change other interfaces. Remove the test qdisc before trying another example.

```bash
sudo tc qdisc del dev "$DEV" root
```

## Show the qdisc

```bash
tc qdisc show dev "$DEV"
```

## Common command

```bash
LATENCY="100ms"
sudo tc qdisc add dev "$DEV" root netem delay "$LATENCY" 5ms 10%
```

## Delay

### Add 100 ms of delay

Measure the baseline before you add the rule:

```bash
ping -c 4 "$TARGET"
```

Example output:

```text
PING 8.8.8.8 (8.8.8.8) 56(84) bytes of data.
64 bytes from 8.8.8.8: icmp_seq=1 ttl=54 time=33.5 ms
64 bytes from 8.8.8.8: icmp_seq=2 ttl=54 time=30.3 ms
64 bytes from 8.8.8.8: icmp_seq=3 ttl=54 time=30.2 ms
64 bytes from 8.8.8.8: icmp_seq=4 ttl=54 time=31.0 ms

--- 8.8.8.8 ping statistics ---
4 packets transmitted, 4 received, 0% packet loss, time 3000ms
rtt min/avg/max/mdev = 30.155/31.228/33.528/1.363 ms
```

Add the rule and measure again:

```bash
sudo tc qdisc add dev "$DEV" root netem delay 100ms
ping -c 4 "$TARGET"
```

Example output:

```text
PING 8.8.8.8 (8.8.8.8) 56(84) bytes of data.
64 bytes from 8.8.8.8: icmp_seq=1 ttl=54 time=130 ms
64 bytes from 8.8.8.8: icmp_seq=2 ttl=54 time=130 ms
64 bytes from 8.8.8.8: icmp_seq=3 ttl=54 time=136 ms
64 bytes from 8.8.8.8: icmp_seq=4 ttl=54 time=130 ms

--- 8.8.8.8 ping statistics ---
4 packets transmitted, 4 received, 0% packet loss, time 3003ms
rtt min/avg/max/mdev = 130.136/131.612/135.942/2.500 ms
```

Remove the rule and verify that the latency returns to the baseline:

```bash
sudo tc qdisc del dev "$DEV" root
ping -c 4 "$TARGET"
```

Example output:

```text
PING 8.8.8.8 (8.8.8.8) 56(84) bytes of data.
64 bytes from 8.8.8.8: icmp_seq=1 ttl=54 time=30.1 ms
64 bytes from 8.8.8.8: icmp_seq=2 ttl=54 time=30.1 ms
64 bytes from 8.8.8.8: icmp_seq=3 ttl=54 time=35.0 ms
64 bytes from 8.8.8.8: icmp_seq=4 ttl=54 time=30.2 ms

--- 8.8.8.8 ping statistics ---
4 packets transmitted, 4 received, 0% packet loss, time 3004ms
rtt min/avg/max/mdev = 30.096/31.351/35.044/2.132 ms
```

![](tc-100ms.png)

### Add 100 ms of delay with 10 ms of variation

```bash
sudo tc qdisc add dev "$DEV" root netem delay 100ms 10ms
```

### Add variation with 10% correlation

```bash
sudo tc qdisc add dev "$DEV" root netem delay 100ms 10ms 10%
```

## Packet loss

### Drop 0.1% of packets

```bash
sudo tc qdisc add dev "$DEV" root netem loss 0.1%
```

### Drop 0.1% of packets with 10% correlation

```bash
sudo tc qdisc add dev "$DEV" root netem loss 0.1% 10%
```

## Packet duplication and corruption

### Duplicate 1% of packets

```bash
sudo tc qdisc add dev "$DEV" root netem duplicate 1%
```

### Corrupt 0.1% of packets（封包損毀）

```bash
sudo tc qdisc add dev "$DEV" root netem corrupt 0.1%
```
