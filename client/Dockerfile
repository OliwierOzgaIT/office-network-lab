FROM alpine:3.25.1
RUN apk add --no-cache bind-tools curl tcpdump iproute2 netcat-openbsd
COPY dhcp-event.sh /usr/local/bin/dhcp-event.sh
COPY start.sh /start.sh
RUN chmod +x /usr/local/bin/dhcp-event.sh /start.sh
CMD ["/start.sh"]
