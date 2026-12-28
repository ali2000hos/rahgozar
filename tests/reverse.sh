#!/bin/sh
# Syntax-checks all tracked and new Lua files and unit-tests gen_reverse() with the Lua 5.1
# inside a local Redis image (no Lua install needed). Run from the repo root.
set -eu
src=luci-app-passwall2/luasrc
c=rahgozar-lua-$$
docker run -d --rm --name "$c" redis:alpine >/dev/null
unit=$(mktemp)
trap 'rm -f "$unit"; docker stop "$c" >/dev/null' EXIT
until docker exec "$c" redis-cli ping >/dev/null 2>&1; do sleep 0.2; done

git ls-files -co --exclude-standard "$src/*.lua" | while IFS= read -r f; do
 [ -f "$f" ] || continue
	out=$(sed '1{/^#!/d;}' "$f" | docker exec -i "$c" redis-cli -x SCRIPT LOAD)
	case $out in *ERR*) echo "FAIL syntax $f: $out"; exit 1 ;; esac
	echo "syntax ok: $f"
done

{
	cat <<'LUA'
local flag, inbounds = "acl_default", {}
local GLOBAL = { DNS_HOSTNAME = {} }
local api = { log = function() end, TMP_PATH = "/tmp/x", datatypes = { hostname = function() return true end } }
local sys = { call = function() end }
LUA
	sed -n '/local reverse_tags, reverse_rules/,/function gen_outbound_get_tag/p' "$src/passwall2/util_xray.lua" | sed '$d'
	cat <<'LUA'
local node = { [".name"] = "n1", reverse_port = "8443", reverse_uuid = "00000000-0000-0000-0000-000000000000",
	reverse_private_key = "k", reverse_short_id = "ab", reverse_dest = "example.com:443" }
assert(gen_reverse(node) == "reverse-n1")
assert(gen_reverse(node) == "reverse-n1" and #inbounds == 2 and #reverse_rules == 1, "added once")
assert(inbounds[1].listen == "127.0.0.1" and inbounds[1].port == 8444)
local portal = inbounds[2]
assert(portal.port == 8443 and portal.settings.clients[1].reverse.tag == "reverse-n1")
assert(portal.streamSettings.realitySettings.serverNames[1] == "example.com")
assert(GLOBAL.DNS_HOSTNAME["example.com"], "dest resolves directly")
-- fail closed
node[".name"], node.reverse_private_key = "n2", ""
assert(gen_reverse(node) == "blackhole")
node.reverse_private_key, flag = "k", "acl_other"
assert(gen_reverse(node) == "blackhole")
assert(#inbounds == 2)
return "PASS"
LUA
} > "$unit"
out=$(docker exec -i "$c" sh -c 'cat >/tmp/t.lua; redis-cli --eval /tmp/t.lua' < "$unit" 2>&1) || true
echo "unit: $out"; [ "$out" = PASS ]
