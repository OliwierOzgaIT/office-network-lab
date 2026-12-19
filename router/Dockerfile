FROM alpine:3.25.1
RUN apk add --no-cache iptables iproute2 tcpdump netcat-openbsd bind-tools
COPY start.sh /start.sh
RUN chmod +x /start.sh
CMD ["/start.sh"]
