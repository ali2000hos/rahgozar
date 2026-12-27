#!/bin/sh
# Real tunnel test: the portal config comes from gen_reverse() in util_xray.lua (or, when
# tests/openwrt.sh passes PORTAL_DIR, from the full gen_config run on OpenWrt), the bridge
# config from docs/reverse-server.md, both run on the official Xray image. A request entering
# the portal must reach the internet through the bridge. Run from the repo root.
set -eu
xray=ghcr.io/xtls/xray-core:26.12.22
src=luci-app-passwall2/luasrc/passwall2/util_xray.lua
tmp=$(mktemp -d)
n=rahgozar-e2e-$$
cleanup() {
	docker rm -f "$n-lua" "$n-portal" "$n-bridge" "$n-curl" >/dev/null 2>&1 || true
	docker network rm "$n" >/dev/null 2>&1 || true
	rm -rf "$tmp"
}
trap cleanup EXIT
docker network create "$n" >/dev/null
docker run -d --name "$n-lua" --network "$n" redis:alpine >/dev/null
until docker exec "$n-lua" redis-cli ping >/dev/null 2>&1; do sleep 0.2; done

if [ -n "${PORTAL_DIR:-}" ]; then
	. "$PORTAL_DIR/portal.env"
	uuid=$UUID public=$PUBLIC
	cp "$PORTAL_DIR/portal.json" "$tmp/portal.json"
	socks=1070
else
keys=$(docker run --rm "$xray" x25519)
private=$(echo "$keys" | awk -F': *' '/^Private/{print $2}')
public=$(echo "$keys" | awk -F': *' '/Public/{print $2}')
uuid=$(docker run --rm "$xray" uuid)

{
	cat <<LUA
local private, uuid = "$private", "$uuid"
LUA
	cat <<'LUA'
local flag, inbounds = "acl_default", {}
local GLOBAL = { DNS_HOSTNAME = {} }
local api = { log = function() end, TMP_PATH = "/tmp/x", datatypes = { hostname = function() return true end } }
local sys = { call = function() end }
LUA
	sed -n '/local reverse_tags, reverse_rules/,/function gen_outbound_get_tag/p' "$src" | sed '$d'
	cat <<'LUA'
local tag = gen_reverse({ [".name"] = "n1", reverse_port = "8443", reverse_uuid = uuid,
	reverse_private_key = private, reverse_short_id = "ab12", reverse_dest = "www.microsoft.com:443" })
-- test-only entry point, standing in for the transparent proxy inbounds
table.insert(inbounds, { tag = "probe", port = 18080, protocol = "tunnel",
	settings = { allowedNetwork = "tcp", rewriteAddress = "example.com", rewritePort = 80 } })
table.insert(reverse_rules, { inboundTag = { "probe" }, outboundTag = tag })
return cjson.encode({ log = { loglevel = "warning" }, inbounds = inbounds,
	outbounds = { { tag = "direct", protocol = "freedom", settings = { firewall = { { action = "allow" } } },
		streamSettings = { sockopt = { mark = 255 } } } },
	routing = { rules = reverse_rules } })
LUA
} > "$tmp/gen.lua"
docker exec -i "$n-lua" sh -c 'cat >/tmp/g.lua; redis-cli --raw --eval /tmp/g.lua' < "$tmp/gen.lua" > "$tmp/portal.json"

socks=
fi

python3 -I - docs/reverse-server.md "$n-portal" "$uuid" "$public" > "$tmp/bridge.json" <<'PY'
import json, re, sys
doc, host, uuid, public = sys.argv[1:]
text = open(doc).read()
for key, value in {"<ROUTER_IP>": host, "<UUID>": uuid, "<PUBLIC_KEY>": public,
                   "<HOST_OF_DEST>": "www.microsoft.com", "<SHORT_ID>": "ab12"}.items():
    text = text.replace(key, value)
to_router, exit_, rule = [json.loads(b) for b in re.findall(r"```json\n(.*?)```", text, re.S)]
print(json.dumps({"log": {"loglevel": "warning"},
    "outbounds": [{"tag": "block", "protocol": "blackhole"}, to_router, exit_],
    "routing": {"rules": [rule]}}))
PY
chmod 755 "$tmp"; chmod 644 "$tmp"/*.json

for side in portal bridge; do
	docker run --rm -v "$tmp:/cfg:ro" "$xray" run -test -c "/cfg/$side.json" | tail -1
done

# generated configs are entered through their SOCKS inbound, the hand-built one through a tunnel inbound
if [ -n "$socks" ]; then
	docker run -d --platform "$PROBE_PLATFORM" --name "$n-curl" --network "$n" "$PROBE_IMAGE" sleep 3600 >/dev/null
	probe() { docker exec "$n-curl" curl -s -m 8 --socks5-hostname "$n-portal:$socks" http://example.com/; }
else
	probe() { docker exec "$n-lua" wget -qO- -T 8 --header 'Host: example.com' "http://$n-portal:18080/" 2>/dev/null; }
fi

docker run -d --name "$n-portal" --network "$n" --cap-add NET_ADMIN -v "$tmp:/cfg:ro" "$xray" run -c /cfg/portal.json >/dev/null
until docker exec "$n-lua" nc -z "$n-portal" "${socks:-18080}"; do sleep 0.2; done
if probe >/dev/null; then echo "FAIL: reachable without a bridge"; exit 1; fi
echo "ok: blocked without a bridge"

docker run -d --name "$n-bridge" --network "$n" -v "$tmp:/cfg:ro" "$xray" run -c /cfg/bridge.json >/dev/null
start=$(date +%s)
until probe | grep -q 'Example Domain' || [ $(($(date +%s) - start)) -ge 60 ]; do sleep 1; done
echo "waited $(($(date +%s) - start))s for the tunnel"
if probe | grep -q 'Example Domain'; then
	echo "PASS: traffic went portal -> bridge -> internet"
else
	echo "FAIL"
	docker logs "$n-portal" 2>&1 | tail -15
	docker logs "$n-bridge" 2>&1 | tail -15
	exit 1
fi
