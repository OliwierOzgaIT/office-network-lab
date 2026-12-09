#!/bin/sh
# udhcpc runs this script with the answer from the DHCP server in environment variables:
# $ip, $mask, $router, $dns, $domain, $search, $lease

case "$1" in
    deconfig)
        ip addr flush dev "$interface"
        ;;
    bound|renew)
        ip addr flush dev "$interface"
        ip addr add "$ip/$mask" dev "$interface"
        for r in $router; do
            ip route replace default via "$r" dev "$interface"
            break
        done

        # Docker mounts resolv.conf from outside, so overwrite its content instead of replacing the file
        {
            [ -n "$search" ] && echo "search $search" || { [ -n "$domain" ] && echo "search $domain"; }
            for d in $dns; do echo "nameserver $d"; done
        } > /etc/resolv.conf

        echo "$1: got $ip/$mask, gateway $router, DNS $dns, lease $lease s"
        ;;
esac
