#!/bin/sh
# Runs inside the OpenWrt container, see tests/openwrt.sh.
set -eu
mkdir -p /var/lock /var/run/ubus /tmp/etc /tmp/log
# LuCI's uci model talks over ubus, which procd would normally start
if ! pidof ubusd >/dev/null; then
	ubusd >/dev/null 2>&1 &
	sleep 1
	rpcd >/dev/null 2>&1 &
	sleep 1
fi

if [ "${1:-}" = ui ]; then
	echo 'root:rahgozar-test' | chpasswd 2>/dev/null || printf 'rahgozar-test\nrahgozar-test\n' | passwd root >/dev/null
	for f in /etc/uci-defaults/*; do (. "$f") >/dev/null 2>&1 || true; done
	# procd does not run in a container, and LuCI's page header needs its "system" ubus object
	mkdir -p /usr/libexec/rpcd
	cat > /usr/libexec/rpcd/system <<'STUB'
#!/bin/sh
case "$1 $2" in
	"list "*) echo '{"board":{},"info":{}}' ;;
	"call board") echo '{"hostname":"rahgozar-test","model":"container","release":{"description":"OpenWrt test"},"kernel":"test","system":"test"}' ;;
	"call info") echo '{"uptime":1,"localtime":0,"load":[0,0,0],"memory":{"total":1,"free":1,"available":1,"buffered":0,"shared":0,"cached":0},"swap":{"total":0,"free":0}}' ;;
esac
STUB
	chmod +x /usr/libexec/rpcd/system
	kill $(pidof rpcd) 2>/dev/null || true
	sleep 1
	rpcd >/dev/null 2>&1 &
	sleep 2
	uhttpd -p 0.0.0.0:80 -h /www -x /cgi-bin -u /ubus
	exit 0
fi

keys=$(xray x25519)
private=$(echo "$keys" | awk -F': *' '/^Private/{print $2}')
public=$(echo "$keys" | awk -F': *' '/Public/{print $2}')
uuid=$(xray uuid)
printf 'UUID=%s\nPUBLIC=%s\nSHORT_ID=ab12\nHOST=www.microsoft.com\n' "$uuid" "$public" > /tmp/portal.env

cp /usr/share/passwall2/0_default_config /etc/config/passwall2
uci -q batch <<UCI
set passwall2.rev=nodes
set passwall2.rev.remarks='Tunnel'
set passwall2.rev.type='Xray'
set passwall2.rev.protocol='_reverse'
set passwall2.rev.reverse_port='8443'
set passwall2.rev.reverse_uuid='$uuid'
set passwall2.rev.reverse_private_key='$private'
set passwall2.rev.reverse_short_id='ab12'
set passwall2.rev.reverse_dest='www.microsoft.com:443'
set passwall2.plain=nodes
set passwall2.plain.remarks='Plain'
set passwall2.plain.type='Xray'
set passwall2.plain.protocol='vless'
set passwall2.plain.address='192.0.2.1'
set passwall2.plain.port='443'
set passwall2.plain.uuid='$uuid'
set passwall2.plain.transport='raw'
set passwall2.shunt=nodes
set passwall2.shunt.remarks='Shunt'
set passwall2.shunt.type='Xray'
set passwall2.shunt.protocol='_shunt'
set passwall2.shunt.default_node='rev'
set passwall2.shunt.default_proxy_tag='plain'
set passwall2.@global[0].node='rev'
UCI
uci commit passwall2

# the arguments app.sh passes for the main instance
gen() { # flag node
	lua /usr/lib/lua/luci/passwall2/util_xray.lua gen_config "{\"flag\":\"$1\",\"node\":\"$2\",\"loglevel\":\"warning\",
		\"redir_port\":\"1041\",\"tcp_proxy_way\":\"redirect\",\"dns_listen_port\":\"15353\",
		\"local_socks_address\":\"0.0.0.0\",\"local_socks_port\":\"1070\",
		\"direct_dns_udp_server\":\"127.0.0.11\",\"direct_dns_udp_port\":\"53\",\"direct_dns_query_strategy\":\"UseIPv4\",
		\"remote_dns_tcp_server\":\"1.1.1.1\",\"remote_dns_tcp_port\":\"53\",\"remote_dns_query_strategy\":\"UseIPv4\"}"
}

cat > /tmp/check.lua <<'LUA'
local jsonc = require "luci.jsonc"
local name, mode = arg[1], arg[2]
local c = assert(jsonc.parse(io.read("*a")), name .. ": not JSON")
local inbound, outbound = {}, {}
for _, i in ipairs(c.inbounds) do inbound[i.tag or ""] = i end
for _, o in ipairs(c.outbounds) do outbound[o.tag or ""] = o end
local function rule_to(tag)
	for _, r in ipairs(c.routing.rules) do if r.outboundTag == tag then return true end end
end
if mode == "blocked" then
	assert(not inbound["reverse-in-rev"], name .. ": portal opened outside the main instance")
	assert(rule_to("blackhole"), name .. ": not failing closed")
else
	assert(inbound["reverse-in-rev"] and inbound["reverse-dest-rev"], name .. ": portal inbounds missing")
	assert(rule_to("reverse-rev"), name .. ": nothing routes into the tunnel")
	assert(c.routing.rules[#c.routing.rules].outboundTag == "reverse-rev", name .. ": default is not the tunnel")
	local bootstrap, direct
	for _, s in ipairs(c.dns.servers) do
		for _, d in ipairs(s.domains or {}) do if d:find("www.microsoft.com", 1, true) then bootstrap = true end end
		if s.address == "127.0.0.11" then direct = true end
	end
	assert(direct and bootstrap, name .. ": DNS is missing the direct or the bootstrap server")
end
print("ok: " .. name)
LUA

gen acl_default rev > /tmp/portal.json
lua /tmp/check.lua "reverse as main node" < /tmp/portal.json
xray run -test -format json -c /tmp/portal.json | tail -1
gen acl_default shunt > /tmp/shunt.json
lua /tmp/check.lua "reverse as shunt default, preproxy ignored" < /tmp/shunt.json
xray run -test -format json -c /tmp/shunt.json | tail -1
gen acl_other rev > /tmp/other.json
lua /tmp/check.lua "outside the main instance" blocked < /tmp/other.json
grep -q '"mark": *255' /tmp/portal.json

# tunnel status, with a real portal, bridge and stranger on this system's netstat
status() {
	lua -e 'for _, t in ipairs(require("luci.passwall2.api").reverse_status()) do io.write(t.port, "=", tostring(t.connected), " ") end'
}
expect() { # wanted label
	i=0
	until [ "$(status)" = "$1" ] || [ $i -ge 30 ]; do sleep 1; i=$((i + 1)); done
	[ "$(status)" = "$1" ] || { echo "FAIL: $2: got '$(status)'"; netstat -tn; exit 1; }
	echo "ok: status $2"
}
# the bridge runs the very text the "Copy server config" button hands out
lua -e 'io.write((require("luci.passwall2.api").reverse_server_config("rev")))' > /tmp/server.json
grep -q "$public" /tmp/server.json || { echo "FAIL: server config lacks the public key"; exit 1; }
! grep -qF "$private" /tmp/server.json || { echo "FAIL: server config leaks the private key"; exit 1; }
grep -q '<ROUTER_IP>' /tmp/server.json || { echo "FAIL: a private address was filled in"; exit 1; }
sed 's/<ROUTER_IP>/127.0.0.1/' /tmp/server.json > /tmp/bridge.json
# the "Copy tunnel link" button: the same connection as one vless:// line for a panel
lua -e 'io.write((select(3, require("luci.passwall2.api").reverse_server_config("rev"))))' > /tmp/link.txt
for part in "vless://$uuid@ROUTER_IP:8443?" "pbk=$public&" "sid=ab12&" "sni=www.microsoft.com&" "flow=xtls-rprx-vision&" "security=reality&"; do
	grep -qF "$part" /tmp/link.txt || { echo "FAIL: tunnel link lacks $part"; exit 1; }
done
! grep -qF "$private" /tmp/link.txt || { echo "FAIL: tunnel link leaks the private key"; exit 1; }
echo "ok: tunnel link"

# WARP without Cloudflare: parse a canned registration, then let Xray run the scan config
# against a local UDP port and check the noise packets arrive before the handshake
cat > /tmp/warp.lua <<'LUA'
local warp = require("luci.passwall2.warp")
local jsonc = require("luci.jsonc")
assert(warp.parse_registration("Forbidden") == nil)
local reg = warp.parse_registration(jsonc.stringify({ config = { client_id = "AQID",
	peers = { { public_key = "bmXOC+F1FxEMF9dyiK2H5/1SUtzH0JuVo51h2wPfgyo=" } },
	interface = { addresses = { v4 = "172.16.0.2", v6 = "2606:4700::2" } } } }))
assert(reg.addresses[1] == "172.16.0.2/32" and reg.addresses[2] == "2606:4700::2/128")
local config = warp.scan_config(reg, "yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk=", { address = "127.0.0.1", port = 40999 }, 40998)
assert(table.concat(config.outbounds[1].settings.reserved, ",") == "1,2,3")
assert(table.concat(warp.reserved("AAEC"), ",") == "0,1,2")
io.write(jsonc.stringify(config))
LUA
lua /tmp/warp.lua > /tmp/warp.json
cat > /tmp/udp.lua <<'LUA'
local nixio = require("nixio")
local s = assert(nixio.socket("inet", "dgram"))
assert(s:bind("127.0.0.1", 40999))
s:setopt("socket", "rcvtimeo", 3)
local sizes = {}
while true do
	local data = s:recvfrom(2048)
	if not data then break end
	sizes[#sizes + 1] = #data
	if #data == 148 then break end
end
print(table.concat(sizes, " "))
LUA
lua /tmp/udp.lua > /tmp/warp.udp &
udp_pid=$!
xray run -c /tmp/warp.json >/dev/null 2>&1 &
warp_pid=$!
sleep 1
curl -s -m 2 -x socks5h://127.0.0.1:40998 http://192.0.2.1/ >/dev/null 2>&1 || true
kill $warp_pid 2>/dev/null || true
wait $udp_pid
# three noise packets, then the 148-byte WireGuard handshake
awk '{ exit !(NF >= 4 && $NF == 148) }' /tmp/warp.udp && echo "ok: WARP noise then handshake: $(cat /tmp/warp.udp)" ||
	{ echo "FAIL: WARP packets were: $(cat /tmp/warp.udp)"; exit 1; }

# the endpoint scan against a WireGuard server on this router: it must skip the dead port
cat > /tmp/scan.lua <<'LUA'
local api = require("luci.passwall2.api")
local warp = require("luci.passwall2.warp")
local jsonc = require("luci.jsonc")
local client, server = api.gen_wireguard_key(), api.gen_wireguard_key()
require("nixio.fs").writefile("/tmp/wgserver.json", jsonc.stringify({
	inbounds = { { listen = "127.0.0.1", port = 40997, protocol = "wireguard", settings = {
		secretKey = server.private_key, noKernelTun = true, peers = { { publicKey = client.public_key, allowedIPs = { "172.16.0.2/32" } } } } } },
	outbounds = { { protocol = "freedom" } } }))
os.execute("xray run -c /tmp/wgserver.json >/dev/null 2>&1 & echo $! > /tmp/wgserver.pid; sleep 1")
local reg = { public_key = server.public_key, client_id = "AQID", addresses = { "172.16.0.2/32" } }
local best, ms = warp.scan(api.finded_com("xray"), reg, client.private_key,
	{ { address = "127.0.0.1", port = 40996 }, { address = "127.0.0.1", port = 40997 } })
assert(best and best.port == 40997, "no endpoint found")
print("ok: WARP scan picked the live endpoint, " .. ms .. " ms")
-- the node exactly as the button stores it
for k, v in pairs(warp.node_values(reg, client.private_key, best)) do
	if type(v) == "table" then
		for _, item in ipairs(v) do os.execute(("uci add_list passwall2.warptest.%s='%s'"):format(k, item)) end
	else
		if k == "type" then os.execute("uci set passwall2.warptest=nodes") end
		os.execute(("uci set passwall2.warptest.%s='%s'"):format(k, v))
	end
end
LUA
uci set passwall2.warptest=nodes
lua /tmp/scan.lua
uci commit passwall2
probe=$(uci -q get passwall2.@global_other[0].url_test_url || true)
uci set passwall2.@global_other[0].url_test_url=http://1.1.1.1/
uci commit passwall2
result=$(/usr/share/passwall2/test.sh url_test_node warptest)
kill "$(cat /tmp/wgserver.pid)"
uci delete passwall2.warptest
if [ -n "$probe" ]; then uci set passwall2.@global_other[0].url_test_url="$probe"; else uci delete passwall2.@global_other[0].url_test_url; fi
uci commit passwall2
case "$result" in
	301:*|200:*) echo "ok: saved WARP node carries traffic ($result)" ;;
	*) echo "FAIL: saved WARP node answered '$result'"; exit 1 ;;
esac

# status page checks: a refusal cannot be produced here, so classify canned curl lines
cat > /tmp/probe.lua <<'LUA'
local api = require("luci.passwall2.api")
local studio = { code = 302, redirect = "/welcome" }
local r = api.probe_results(table.concat({
	"PROBE https://a/ 401 0.2 ", "PROBE https://b/ 403 0.1 ", "PROBE https://c/ 000 0.000000 ",
	"PROBE https://d/ 302 0.1 https://d/welcome", "PROBE https://e/ 302 0.1 https://x/available-regions",
	"PROBE https://f/ 200 0.1 " }, "\n"))
local function check(want, service, url)
	local got = api.probe_state(service, r[url])
	assert(got == want, url .. ": " .. got .. ", wanted " .. want)
end
check("ok", { code = 401 }, "https://a/")
check("blocked", { code = 401 }, "https://b/")
check("none", { code = 401 }, "https://c/")
check("none", { code = 401 }, "https://missing/")
check("ok", studio, "https://d/")
check("blocked", studio, "https://e/")
check("unclear", { code = 401 }, "https://f/")
assert(r["https://a/"].ms == 200)
print("ok: status page probes")
LUA
lua /tmp/probe.lua
xray run -c /tmp/portal.json >/tmp/portal.log 2>&1 &
portal_pid=$!
sleep 2
expect "8443=false " "without a bridge"
sleep 60 | nc 127.0.0.1 8443 >/dev/null 2>&1 &
stranger_pid=$!
sleep 3
[ "$(netstat -tn | grep -c '8443 .*ESTABLISHED')" -ge 1 ] || { echo "FAIL: stranger not connected"; exit 1; }
expect "8443=false " "with only a stranger"
xray run -format json -c /tmp/bridge.json >/tmp/bridge.log 2>&1 &
bridge_pid=$!
expect "8443=true " "with the bridge and a stranger"
curl -s -m 10 --socks5-hostname 127.0.0.1:1070 http://example.com/ | grep -q 'Example Domain' && echo "ok: request forwarded by the copied config" ||
	{ echo "FAIL: copied config does not forward"; exit 1; }
kill $bridge_pid
expect "8443=false " "after the bridge stopped"
kill $portal_pid $stranger_pid 2>/dev/null || true

# firewall: the two functions exactly as app.sh defines them
TMP_PATH=/tmp/etc/passwall2
eval "$(sed -n '/^open_reverse_ports()/,/^}/p;/^close_reverse_ports()/,/^}/p' /usr/share/passwall2/app.sh)"
[ -f "$TMP_PATH/reverse_port/8443" ] || { echo "FAIL: generator did not record the port"; exit 1; }
uci set firewall.rahgozar_reverse_9999=rule; uci commit firewall # left over from a crash
open_reverse_ports || true
! uci -q get firewall.rahgozar_reverse_9999 >/dev/null || { echo "FAIL: stale firewall rule kept"; exit 1; }
[ "$(uci -q get firewall.rahgozar_reverse_8443.dest_port)" = 8443 ] || { echo "FAIL: firewall rule missing"; exit 1; }
fw4 print 2>/dev/null | grep -q 'rahgozar_reverse_8443' && echo "ok: fw4 renders the WAN accept rule" ||
	{ echo "FAIL: fw4 does not render the rule"; exit 1; }
close_reverse_ports || true
! uci -q get firewall.rahgozar_reverse_8443 >/dev/null || { echo "FAIL: firewall rule left behind"; exit 1; }
echo "ok: firewall rule removed on stop"
