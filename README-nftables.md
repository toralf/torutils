[![StandWithUkraine](https://raw.githubusercontent.com/vshymanskyy/StandWithUkraine/main/badges/StandWithUkraine.svg)](https://github.com/vshymanskyy/StandWithUkraine/blob/main/docs/README.md)

# Torutils

Few tools for a Tor relay.

This guide is about the _nftables_ variant.
Hint: For _iptables_ (the scripted solution) proceed with [README-iptables.md](./README-iptables.md).

## DDoS protection

Protect a linux system against DDoS attacks ¹ at [network level](https://thermalcircle.de/doku.php?id=blog:linux:nftables_packet_flow_netfilter_hooks_detail)
as seen in this example:

![image](./doc/dopped_ipv4_2024-03.jpg)

Another example is [this](./doc/network-metric-July-3rd.jpg).
It reminds me of university lectures on signal processing and detecting sonar echoes in received data.

¹ ticket [40636](https://gitlab.torproject.org/tpo/core/tor/-/issues/40636)
and [40093](https://gitlab.torproject.org/tpo/community/support/-/issues/40093)
of the [Tor project](https://www.torproject.org/).

### Idea

A remote system is considered malicious if its connection attempts to the local Tor instance over a short time interval exceed the expected threshold.
Block such systems for a long time interval.
Further considerations:

- never touch established connections
- avoid overblock

### Quick start

Copy the rules from [nftables-ingress.conf](./nftables-ingress.conf) into your own configuration.

**Or:**

Replace `LOCAL_V4_ADDRESS`, `LOCAL_V6_ADDRESS` and `TOR_PORT` in [nftables-ingress.conf](./nftables-ingress.conf) with your values.
Lint it:

```bash
nft -c -f <file>
```

Load it

```bash
nft -f <file>
```

If the Tor server works as expected - enjoy it.
Persist the ruleset in _/etc/nftables.conf_ (make a backup before).
If something went wrong then restore the backup and run the 2 commands above again.
Check the [Configuration](#configuration) section for more info before.

### The Rule Set

1. trust a connection attempt from a Tor authority node
2. block the source¹ for 24 hours if the connection attempt rate exceeds 8/min² within last 5 minutes
3. block the source¹ for 24 hours if the connection attempt rate exceeds 24/hour within last 2 hours³
4. ignore the connection attempt if there are already 8 established connections³
5. accept the connection attempt

The ruleset applies to each Tor instance of a system separately.
But the block is effective for all Tor instances at a system.

¹ Per default the _source_ is a single IPv4 address or a /64 IPv6 address block respectively.

² Values were discussed in the ticket [40636](https://gitlab.torproject.org/tpo/core/tor/-/issues/40636#note_2844146).

³ Avoid overblocking even if the _source_ and/or the local system are rebooted few times in a row.

I developed a [script](./tools/get_blocked_relays.sh) to query remote Tor server for blocked Tor relays.
As time of writing up to 0.5% (ipv4) and 2% (ipv6) of Tor relays are blocked.

### Configuration

If you run more than 1 Tor instance at the same system then put all [Tor ip address, Tor OR port] pairs
into the `tor_v4` and `tor_v6` set.
For a Snowflake standalone proxy or to open more local ports use
[nftables-ingress-full.conf](./nftables-ingress-full.conf).

I do tweak certain sysctl settings under _/etc/sysctl.d/_.
The [generic](https://github.com/toralf/tor-relays/blob/main/playbooks/roles/setup_common/files/20generic.conf)
ones are inspired by [KSPP](https://kspp.github.io/Recommended_Settings#sysctls).
The [packet filter](https://github.com/toralf/tor-relays/blob/main/playbooks/roles/setup_common/tasks/base.yaml#L98)
settings were derived from inspecting metrics for my tiny VPS instances and at my bare metal server.

### Metrics

The script [metrics-firewall.sh](./metrics-firewall.sh) exports firewall metrics in Prometheus format.
More details are in [dashboards](./dashboards/README.md).
I mainly use the dashboard [node.json](./dashboards/node.json) and [tor-relay.json](./dashboards/tor-relay.json).

## Avoid abuse complaints / server blocking

Hint: For _iptables_ proceed with [README-iptables.md](./README-iptables.md#avoid-abuse-complaints--server-blocking).

Every then and when Tor relay operators do get undesired abuse complaints from their hoster.
Details are in [this](https://gitlab.torproject.org/tpo/network-health/analysis/-/issues/105) ticket.
To avoid complaints I do slew the egress traffic to network segments full of Tor relays.
Download [nftables-egress.conf](./nftables-egress.conf), check and load it via

```bash
nft -c -f nftables-egress.conf && nft -f nftables-egress.conf
```

Persist it by appending it to your existing nftables config file.

## Few more DDoS examples

Graphs¹ of rx/tx packets, traffic and socket counts from [5th](./doc/network-metric-Nov-5th.svg),
[6th](./doc/network-metric-Nov-6th.svg) and [7th](./doc/network-metric-Nov-7th.svg) of Nov
show the results for few DDoS attacks over 3 days for 2 relays.
A heavy attack was observed at [12th](./doc/network-metric-Nov-12th.svg) of Nov.
A periodic drop down of the socket count metric, vanishing over time, appeared at
[5th](./doc/network-metric-Dec-05th.svg) of Dec.
Current attacks e.g. at the [7th](./doc/network-metric-Mar-7th.svg) of March are still handled well.
Few more helper scripts were developed to analyze the attack vector.
Look [here](./misc/README.md) for details.

¹ using [sysstat](https://sysstat.github.io/)

# Misc stuff

## Query Tor via its API

### Relay summary

[info.py](./tools/info.py) gives a summary of all Tor related TCP connections, e.g.:

```bash
export PYTHONPATH=~/stem
./info.py --address 127.0.0.1 --ctrlport 9051

 0.5.0.0-alpha-dev   uptime: 1-21:56:55   flags: Fast, Guard, HSDir, Running, Stable, V2Dir, Valid
+------------------------------+-------+-------+
| Type                         |  IPv4 |  IPv6 |
+------------------------------+-------+-------+
| Inbound to OR from relay     |  1908 |   377 |
| Inbound to OR from non-relay |  2223 |    51 |
| Inbound to ControlPort       |     1 |       |
| Outbound to relay OR         |  4703 |  2136 |
| Outbound to relay non-OR     |     7 |     1 |
| Outbound as Exit             |       |       |
| Outbound unknown             |    41 |     6 |
+------------------------------+-------+-------+
| Total                        |  8883 |  2571 |
+------------------------------+-------+-------+
 relay OR connections             6611    2513
          unique ips              5420    1703
    1 inbound non-relay v4 with > 9 connections
```

### Watch Tor Exit connections

If your Tor relay is an _Exit_ then [ps.py](./tools/ps.py) gives live statistics about those network connections:

```bash
export PYTHONPATH=~/stem
./ps.py --address 127.0.0.1 --ctrlport 9051
```

### Tor circuit closings

[orstatus.py](./tools/orstatus.py) prints the _closing reason_ to stdout,
[orstatus-stats.sh](./tools/orstatus-stats.sh) prints/plots statistics ([see this example](./doc/orstatus-stats.sh.txt)) from that.

```bash
export PYTHONPATH=~/stem
orstatus.py --ctrlport 9051 --address 127.0.0.1 >>/tmp/orstatus &
sleep 3600
orstatus-stats.sh /tmp/orstatus
```

### Prerequisites

An open Tor control port is needed to query the Tor process via API.
Configure it in /etc/tor/torrc, e.g.:

```console
ControlPort 127.0.0.1:9051
```

The python library [Stem](https://stem.torproject.org/index.html) is needed.
Clone and use it:

```bash
git clone https://github.com/torproject/stem.git
export PYTHONPATH=$PWD/stem
```

## Check expiration of Tor offline keys

[key-expires.py](./tools/key-expires.py) helps to maintain
[Tor offline keys](https://support.torproject.org/relay-operators/offline-ed25519/).
It returns the expiration time in seconds of the mid-term signing key.
A cronjob for that task could look like this:

```bash
seconds=$(sudo ./key-expires.py /var/lib/tor/keys/ed25519_signing_cert)
days=$((seconds / 86400))
[[ $days -lt 23 ]] && echo "Tor signing key expires in less than $days day(s)"
```

If Tor metrics are enabled then this 1-liner does a similar job (replace `9052` with your metrics port):

```bash
date -d@$(curl -s localhost:9052/metrics | grep "^tor_relay_signing_cert_expiry_timestamp" | awk '{ print $2 }')
```

## Search logs for pre-defined text patterns

The script [watch.sh](./tools/watch.sh) helps to constantly monitor host and Tor logs.
It sends findings via _mailx_.

```bash
log=/tmp/${0##*/}.log

# watch syslog
sudo ./watch.sh /var/log/messages ./watch-messages.txt

# watch Tor
sudo ./watch.sh /var/log/tor/notice.log ./watch-tor.txt -v
```

# Participation

Please file issues at [this](https://github.com/toralf/torutils/issues) tracker.

# More

I use [this](https://github.com/toralf/tor-relays/) project to maintain Tor relays, bridges
and Snowflake standalone proxies.
Furthermore, I use it for compile-tests of upcoming Linux kernels.
And, it is the origin of the nftables variant of the ruleset.
