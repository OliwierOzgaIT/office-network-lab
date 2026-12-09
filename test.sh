#!/bin/bash
# Quick check that the lab works. These are the same commands I ran by hand while building it.
export MSYS_NO_PATHCONV=1   # Git Bash on Windows would otherwise rewrite paths inside the commands

passed=0
failed=0

check() {
    local name="$1" host="$2" cmd="$3"
    if docker compose exec -T "$host" sh -c "$cmd" >/dev/null 2>&1; then
        echo "OK    $name"
        passed=$((passed + 1))
    else
        echo "FAIL  $name"
        failed=$((failed + 1))
    fi
}

# Right after "docker compose up" the PCs may still be waiting for the DHCP server
for i in $(seq 1 30); do
    docker compose exec -T pc1 sh -c "ip -4 addr show eth0 | grep -q inet" 2>/dev/null && break
    sleep 2
done

check "pc1 got an address from the DHCP pool"  pc1 "ip -4 addr show eth0 | grep -q 'inet 10.20.10.1[0-9][0-9]/24'"
check "pc2 got its reserved address"           pc2 "ip -4 addr show eth0 | grep -q 'inet 10.20.10.50/24'"
check "default gateway is the router"          pc1 "ip route | grep -q 'default via 10.20.10.254'"
check "intranet.company.lan resolves"          pc1 "dig +short intranet.company.lan | grep -qx 10.20.20.20"
check "reverse lookup of the file server"      pc1 "dig +short -x 10.20.20.30 | grep -qx files.company.lan."
check "intranet opens by its short name"       pc1 "curl -s --max-time 5 http://intranet/ | grep -q 'Company Intranet'"
# dig +short prints its error message to stdout too, so look for an actual address
check "internet names resolve"                 pc1 "dig +short example.com | grep -qE '^[0-9.]+\$'"
check "internet works through the router"      pc1 "curl -s -o /dev/null --max-time 10 https://example.com"
# by IP, so this tests the firewall and not DNS
check "SSH to the file server is blocked"      pc1 "! nc -z -w 3 10.20.20.30 22"
check "the router itself can reach SSH"        router "nc -z -w 3 10.20.20.30 22"

echo
echo "$passed passed, $failed failed"
[ "$failed" -eq 0 ]
