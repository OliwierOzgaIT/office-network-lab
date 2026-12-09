#!/bin/sh
OFFICE=10.20.10.0/24
SERVERS=10.20.20.0/24
LAB=10.20.0.0/16

# Everything that is not allowed below gets dropped
iptables -P FORWARD DROP

# Answers to connections that were already allowed
iptables -A FORWARD -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT

# Office PCs may use DNS, open the intranet and ping the servers
iptables -A FORWARD -s $OFFICE -d $SERVERS -p udp --dport 53 -j ACCEPT
iptables -A FORWARD -s $OFFICE -d $SERVERS -p tcp --dport 53 -j ACCEPT
iptables -A FORWARD -s $OFFICE -d $SERVERS -p tcp --dport 80 -j ACCEPT
iptables -A FORWARD -s $OFFICE -d $SERVERS -p icmp --icmp-type echo-request -j ACCEPT

# Office PCs may go to the internet
iptables -A FORWARD -s $OFFICE ! -d $LAB -j ACCEPT

# The rest, for example SSH to the servers. A separate rule so it has its own counter.
iptables -A FORWARD -s $OFFICE -d $SERVERS -m comment --comment "office to servers, not allowed" -j DROP

# PCs have private addresses, so the router hides them behind its own address on the way out
iptables -t nat -A POSTROUTING -s $OFFICE ! -d $LAB -j MASQUERADE

echo "Router ready, firewall rules:"
iptables -L FORWARD -n -v --line-numbers

exec sleep infinity
