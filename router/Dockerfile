FROM alpine:3.20
RUN apk add --no-cache iptables iproute2 tcpdump netcat-openbsd bind-tools
COPY start.sh /start.sh
RUN chmod +x /start.sh
CMD ["/start.sh"]
