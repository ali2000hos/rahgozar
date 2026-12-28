#!/bin/sh
# Run after tests/openwrt.sh has prepared the local OpenWrt image.
# No router access. A second address stands in for an external resolver.
set -eu
n=rg-dns-lab-$$
net=$n-net
img=rahgozar-owrt:test
platform=linux/amd64
[ "$(uname -m)" != arm64 ] || platform=linux/aarch64_generic
tmp=$(mktemp -d)
cleanup() {
    docker rm -f "$n" "$n-client" "$n-core" >/dev/null 2>&1 || :
    docker network rm "$net" >/dev/null 2>&1 || :
    rm -f "$tmp/xray"
    rmdir "$tmp"
}
trap cleanup EXIT
docker network create --internal "$net" >/dev/null
for name in "$n" "$n-client"; do
    docker run -d --platform "$platform" --network "$net" --cap-add NET_ADMIN \
        --name "$name" "$img" sleep 300 >/dev/null
done
docker create --name "$n-core" ghcr.io/xtls/xray-core:26.12.22 >/dev/null
docker cp "$n-core:/usr/local/bin/xray" "$tmp/xray"
docker cp "$tmp/xray" "$n:/usr/bin/xray"
docker cp luci-app-passwall2/root/usr/share/passwall2/nftables.sh "$n:/tmp/nftables.sh"
ip=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$n")
aliasip=${ip%.*}.200
docker exec -i "$n" sh -es <<'INSIDE'
mkdir -p /var/run
dnsmasq -C /dev/null --no-resolv --no-hosts --bind-interfaces --address=/check.test/192.0.2.10 --user=root
cat >/tmp/x.json <<'JSON'
{"inbounds":[{"port":2001,"protocol":"tunnel","settings":{"allowedNetwork":"udp","followRedirect":true},"streamSettings":{"sockopt":{"tproxy":"tproxy"}}}],"outbounds":[{"protocol":"freedom","settings":{"redirect":"127.0.0.1:29999"}}]}
JSON
# Different answer if Xray actually relays the query.
dnsmasq -C /dev/null --no-resolv --no-hosts --bind-interfaces --listen-address=127.0.0.1 --port=29999 --pid-file=/tmp/upstream.pid --address=/check.test/192.0.2.20 --user=root
xray run -c /tmp/x.json >/tmp/xlog 2>&1 &
sleep 1
kill -0 $!
ip rule add fwmark 77 table 177
ip route add local 0.0.0.0/0 dev lo table 177
nft -f - <<'RULES'
table inet fw4 {
 chain dstnat {
  type nat hook prerouting priority dstnat; policy accept;
  iifname "eth0" jump dstnat_lan comment "!fw4: Handle lan IPv4/IPv6 dstnat traffic"
 }
 chain dstnat_lan {
  meta nfproto ipv4 udp dport 53 counter redirect to :53 comment "!fw4: LAN-DNS-To-Router"
 }
}
table inet passwall2 {
 chain mangle_prerouting {
  type filter hook prerouting priority mangle - 1; policy accept;

 }
 chain PSW2_MANGLE {
  ct direction reply return
  ip protocol udp counter meta mark set 77 tproxy ip to :2001
 }
}
RULES
INSIDE
docker exec "$n" ip addr add "$aliasip/32" dev eth0
probe() {
    answer=$(docker exec "$n-client" nslookup -timeout=2 -retry=1 -type=A check.test "$1" 2>&1) || { echo "$answer"; exit 1; }
    echo "$answer" | grep -Fx "Address: $2" || { echo "$answer"; exit 1; }
}
docker exec "$n" nft "add set inet passwall2 psw2_direct { type ipv4_addr; }"
docker exec "$n" nft "add element inet passwall2 psw2_direct { $ip, 127.0.0.1 }"
docker exec "$n" sh -c 'set -- test; . /tmp/nftables.sh; add_udp4_prerouting'
probe "$ip" 192.0.2.10
probe "$aliasip" 192.0.2.10
probe "$ip" 192.0.2.10
docker exec "$n" nft list chain inet passwall2 PSW2_MANGLE | grep 'counter packets 0 bytes 0'
check_listener() {
    sockets=$(docker exec "$n" netstat -lnup 2>/dev/null | grep -F "$ip:53 ")
    echo "$sockets" | grep /dnsmasq
    if echo "$sockets" | grep -q /xray; then exit 1; fi
}
check_listener
echo "PASS: fw4 redirects DNS to dnsmasq without an Xray socket on the LAN address"
# Other UDP must still take the original early hook.
docker exec -e PROBE_IP="$aliasip" "$n-client" lua -e 'local s=require("nixio").socket("inet","dgram");assert(s:sendto("check",os.getenv("PROBE_IP"),5353))'
docker exec "$n" nft list chain inet passwall2 mangle_prerouting | grep -E 'udp dport != 53 counter packets [1-9]'
echo "PASS: non-DNS UDP still uses the early hook"
docker exec "$n" nft flush chain inet fw4 dstnat_lan
probe "$aliasip" 192.0.2.20
probe "$ip" 192.0.2.10
check_listener
echo "PASS: unredirected DNS still goes through Xray"
docker exec "$n" sh -c 'set -- test; . /tmp/nftables.sh; delete_nftables_batch 1'
rules=$(docker exec "$n" nft list table inet passwall2)
if echo "$rules" | grep -q PSW2_; then exit 1; fi
echo "PASS: stop removes the DNS chain and proxy jumps"
