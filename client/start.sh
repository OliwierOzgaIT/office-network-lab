#!/bin/sh
# Docker already gave this container an address. Throw it away and ask the DHCP server,
# the same way a normal office PC gets its address.
ip addr flush dev eth0

# -f stays in the foreground and keeps renewing the lease, -x sends our hostname to the server
exec udhcpc -f -i eth0 -s /usr/local/bin/dhcp-event.sh -x hostname:"$(hostname)"
