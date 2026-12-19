FROM alpine:3.25.1
# A file server that admins reach over SSH. Office PCs should not be able to.
RUN apk add --no-cache openssh-server iproute2 && ssh-keygen -A
CMD ["sh", "-c", "ip route add 10.20.10.0/24 via 10.20.20.254 && exec /usr/sbin/sshd -D -e"]
