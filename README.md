# Office Network Lab

A small company network in Docker: a DHCP server that gives PCs their addresses, an internal DNS zone `company.lan`, and a router with a firewall between the office network and the server network. I built it to practice the things that come up in every helpdesk and junior admin job: why a PC has no address, why a name does not resolve, why a connection times out.

## What is in it

Two networks, like two VLANs:

| Network | Subnet | What is there |
|---|---|---|
| office | 10.20.10.0/24 | `pc1`, `pc2`, the DHCP server |
| servers | 10.20.20.0/24 | DNS, intranet, file server |

| Container | Address | What it does |
|---|---|---|
| `router` | 10.20.10.254 and 10.20.20.254 | Routes between the two networks, firewall (iptables), NAT to the internet |
| `dhcp` | 10.20.10.10 | Kea DHCP server. Pool 10.20.10.100 to 199, reservation for `pc2` |
| `dns` | 10.20.20.10 | BIND 9 with the zone `company.lan` and a reverse zone. Other names go to public resolvers |
| `intranet` | 10.20.20.20 | nginx with the company intranet page |
| `files` | 10.20.20.30 | File server with SSH, for admins only |
| `pc1`, `pc2` | from DHCP | Office PCs with `dig`, `curl`, `tcpdump` and `nc` |

The PCs throw away the address Docker gives them and ask the DHCP server instead, like a normal PC would. From the DHCP answer they get their address, the default gateway (the router), the DNS server and the search domain, so `curl http://intranet` works without the full name.

## What the firewall allows

From the office to the servers only DNS (53), the intranet (80) and ping. Everything else, for example SSH to the file server, is dropped. The office can go to the internet, and the router hides the PCs behind its own address (NAT). The servers cannot open connections to the office PCs.

The rules are in [router/start.sh](router/start.sh).

## Run it

You need Docker with Compose.

```bash
git clone https://github.com/OliwierOzgaIT/office-network-lab.git
cd office-network-lab
docker compose up -d --build
bash test.sh
```

```
OK    pc1 got an address from the DHCP pool
OK    pc2 got its reserved address
OK    default gateway is the router
OK    intranet.company.lan resolves
OK    reverse lookup of the file server
OK    intranet opens by its short name
OK    internet names resolve
OK    internet works through the router
OK    SSH to the file server is blocked
OK    the router itself can reach SSH

10 passed, 0 failed
```

To look around on a PC yourself:

```bash
docker compose exec pc1 sh
ip addr; ip route; cat /etc/resolv.conf
dig intranet.company.lan
```

## Things I tested by hand

**DHCP, step by step.** I recorded the traffic on `pc1` with tcpdump while it gave its address back and asked for a new one. The recording is in [captures/](captures/) and opens in Wireshark. You can see Release, then Discover, Offer, Request and ACK, and the options from the server: gateway, DNS, lease time.

```bash
docker compose exec pc1 sh -c "tcpdump -i eth0 -n -w /tmp/dhcp.pcap 'port 67 or port 68' & sleep 1; kill -USR2 1; sleep 2; kill -USR1 1; sleep 5; kill %1"
```

(`udhcpc` runs as process 1 in the container. USR2 makes it release the address, USR1 makes it ask for one.)

**Firewall.** From `pc1`, `nc -zv -w 3 files 22` ends with "timed out", while the same command on the router connects at once. The drop rule has its own counter, so you can see the blocked packets:

```bash
docker compose exec router iptables -L FORWARD -n -v --line-numbers
```

```
7        3   180 DROP       all  --  *      *       10.20.10.0/24        10.20.20.0/24        /* office to servers, not allowed */
```

Three packets for one connection attempt, because the PC sends the SYN again when it gets no answer. A DROP looks like a timeout to the user, a REJECT would give "connection refused" right away. For a helpdesk ticket that difference already says a lot.

**"The intranet is down".** With the DNS container stopped:

```
$ curl http://intranet/
curl: (6) Could not resolve host: intranet
$ curl http://10.20.20.20/
<h1>Company Intranet</h1>
```

The server is fine, only the name does not resolve. Checking by IP first saves a lot of time.

## Security choices

This is a home lab, not a certified or audited system. I used CIS Controls v8.1, NIST CSF 2.0 and ISO/IEC 27001:2022 (Annex A) as a checklist, starting with basic cyber hygiene (CIS IG1). In NIST terms this lab is about Protect.

| What I did | Why this way | Based on |
|---|---|---|
| Office PCs and servers are on separate networks, and the router drops everything between them except DNS, the intranet page and ping | Without it any office PC, also an infected one, could try SSH and every other port on the servers. `test.sh` checks that SSH to the file server is blocked | CIS 13.4, NIST PR.IR-01, ISO A.8.22 |
| No port is published on the host. There is no `ports:` in `docker-compose.yml` | DNS and the intranet have no login and no TLS. With published ports, anyone on the same Wi-Fi could use my DNS server and open the intranet | CIS 12.2, NIST PR.IR-01, ISO A.8.22 |
| Only the containers that change their own network get `NET_ADMIN`: the router (firewall), the PCs (DHCP client) and the servers (route back to the office). The DHCP server runs without it. No `privileged`, no `docker.sock` | `NET_ADMIN` lets a process change addresses, routes and firewall rules. A container without it cannot be used for that if someone breaks into it. `privileged` would give much more, close to root on the host | CIS 5.4, NIST PR.AA-05, ISO A.8.2 |
| Zone transfers are turned off in BIND (`allow-transfer { none; }`) | There is no second DNS server, so nobody needs a copy of the zone. BIND 9.18, which the lab used before, allowed it to everyone by default, so any office PC could get the list of all names and addresses with one command | CIS 4.8, NIST PR.PS-01, ISO A.8.9 |
| Supported versions with a full number: `alpine:3.25.1` and `nginx:1.30.9-alpine`, never `latest` | Alpine 3.20 lost support on 1 April 2026 and nginx 1.27 in June 2025, so they got no more security fixes. With `latest` the lab could change on the next build without any change in the repo | CIS 2.2, NIST PR.PS-02, ISO A.8.8 |

**Not covered here:** logging of dropped packets (the router only counts them), TLS for the intranet page, running Kea, sshd and the DHCP client as normal users inside their containers, a backup of the DHCP lease file.

## Problems I ran into

- **The DHCP server did not start.** Kea stopped with `got unexpected keyword "output-options" in loggers map`. I had taken the config from the newest Kea docs, which use a hyphen, but Alpine 3.20 shipped Kea 2.4.1, which still wanted `output_options`. Lesson: read the docs for the version you actually run. Alpine 3.25 has Kea 3.2.1, where the hyphen is the normal name and the underscore is deprecated, so after the update the config uses the hyphen.
- **Every restart of `pc1` took a new address.** After two restarts the lease file had three leases for `pc1`: .100, .101 and .102. Docker gives the container a new random MAC address every time, and to the DHCP server that is a new device. The old leases stay taken until they expire. Here it is one hour, but Windows Server DHCP gives 8 days by default, so on a network where virtual machines are recreated often the pool can run out. `pc2` has a fixed MAC and a reservation, and always gets 10.20.10.50.
- **In the recording every Discover and Request showed up twice.** I first thought `udhcpc` sends everything twice. Recording only incoming traffic (`tcpdump -Q in`) showed that `pc1` gets its own broadcasts back from the Docker bridge, with its own MAC as the source. As far as I can tell this is because Docker turns on hairpin mode on the bridge ports. It does not break anything, but it is good to know before reading a capture.
- **My test passed with DNS turned off.** The check for internet names was `dig +short example.com | grep -q .`, but when the DNS server does not answer, `dig +short` prints its error message to stdout, so grep found text and the check said OK. Now it looks for an actual address. The SSH check had a similar hole: with DNS down, `nc files 22` failed because the name did not resolve, not because of the firewall. Now it uses the IP. I only found both because I ran the tests with things broken on purpose.
- **On Linux the PCs could not reach the servers.** With Docker Desktop on Windows all tests passed. On a Linux host with Docker 29 five of ten failed: the PCs got their addresses, but DNS and the intranet timed out. Docker on Linux drops packets that come to a container from another Docker network, and my router sends exactly such packets. I found it by watching the counters of the DROP rules in `iptables -t raw -L PREROUTING -n -v` on the host. Now each network trusts the bridge of the other one (`trusted_host_interfaces` in `docker-compose.yml`). I checked it on Docker 26, 27, 28 and 29.

## What I learned

- How DHCP works packet by packet (DORA), what is inside the answer, and what reservations and lease times are for
- Writing a DNS zone by hand: SOA, NS, A, CNAME and PTR records, and why the serial has to change after every edit
- Checking the BIND config and zone with `named-checkconf` and `named-checkzone` before starting it. The DNS container does that on every start
- Routing between two networks and why the servers need a route back to the office through the router. Without it the replies go to the wrong gateway
- iptables: default DROP policy, allowing replies with conntrack, NAT with MASQUERADE, and reading the packet counters
- DROP and REJECT look different to the user: a timeout or "connection refused"
- Troubleshooting in order: address, gateway, DNS, then the service itself
- Testing the tests: running them with something broken on purpose
