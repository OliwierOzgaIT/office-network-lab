#!/bin/sh
# Answers to office PCs go back through the router
ip route add 10.20.10.0/24 via 10.20.20.254

# Check the config and the zone before starting, a typo here means no DNS for the whole office
named-checkconf /etc/bind/named.conf || exit 1
named-checkzone company.lan /etc/bind/zones/company.lan.zone || exit 1

exec named -g -u named -c /etc/bind/named.conf
