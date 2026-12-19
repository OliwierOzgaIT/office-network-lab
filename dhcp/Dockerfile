FROM alpine:3.25.1
RUN apk add --no-cache kea-dhcp4 && mkdir -p /run/kea /var/lib/kea
CMD ["kea-dhcp4", "-c", "/etc/kea/kea-dhcp4.conf"]
