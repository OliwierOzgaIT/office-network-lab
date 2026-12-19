FROM alpine:3.25.1
RUN apk add --no-cache bind bind-tools iproute2
COPY start.sh /start.sh
RUN chmod +x /start.sh
CMD ["/start.sh"]
