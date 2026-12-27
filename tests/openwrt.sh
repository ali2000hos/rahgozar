#!/bin/sh
# Runs the real PassWall2 code inside an OpenWrt root filesystem: full gen_config, the tunnel
# with that output, and the firewall functions from app.sh. Run from the repo root.
#   sh tests/openwrt.sh          run all checks and clean up
#   sh tests/openwrt.sh --ui     same, then leave LuCI on http://127.0.0.1:18081 (root / rahgozar-test)
#   PKGS=<dir> sh tests/openwrt.sh   test on OpenWrt 25.12 by installing the built packages with apk
#                                    (<dir>: our two luci apks plus the unpacked upstream dependency zip)
set -eu
platform=linux/aarch64_generic
base=openwrt/rootfs:armsr-armv8-24.10.4
image=rahgozar-owrt:test
release=24.10.4
if [ -n "${PKGS:-}" ]; then release=25.12.7 base=openwrt/rootfs:armsr-armv8-25.12.7 image=rahgozar-owrt:apk; fi
xray=ghcr.io/xtls/xray-core:26.12.22
[ "$(uname -m)" = arm64 ] || { platform=linux/amd64; base=openwrt/rootfs:x86-64-$release; }
n=rahgozar-owrt

if ! docker image inspect "$image" >/dev/null 2>&1; then
	deps="luci luci-compat luci-lua-runtime lua luci-lib-jsonc libuci-lua luci-lib-nixio curl coreutils-nohup ucode-mod-fs"
	install="opkg update >/dev/null && opkg install $deps"
	[ -z "${PKGS:-}" ] || install="apk update >/dev/null && apk add $deps"
	docker rm -f "$n-build" >/dev/null 2>&1 || true
	docker run --platform "$platform" --name "$n-build" "$base" /bin/sh -c "mkdir -p /var/lock && $install" >/dev/null
	docker commit "$n-build" "$image" >/dev/null
	docker rm "$n-build" >/dev/null
fi

tmp=$(mktemp -d)
docker rm -f "$n" >/dev/null 2>&1 || true
cleanup() { [ -n "${keep:-}" ] || docker rm -f "$n" >/dev/null 2>&1 || true; rm -rf "$tmp"; }
trap cleanup EXIT

docker run -d --platform "$platform" --name "$n" --cap-add NET_ADMIN -p 127.0.0.1:18081:80 "$image" /bin/sh -c 'while :; do sleep 3600; done' >/dev/null

app=luci-app-passwall2
if [ -n "${PKGS:-}" ]; then
	# the real packages, with their dependencies resolved by apk; our build is not signed by a known key
	docker cp "$PKGS/." "$n:/root/pkgs"
	docker exec "$n" /bin/sh -c 'cd /root/pkgs && apk add --allow-untrusted ./luci-app-passwall2-*.apk ./luci-i18n-passwall2-fa-*.apk \
		./tcping-*.apk ./geoview-*.apk ./v2ray-geoip-*.apk ./v2ray-geosite-*.apk'
	docker exec "$n" grep -q _reverse /usr/lib/lua/luci/passwall2/util_xray.lua ||
		{ echo "FAIL: the installed package is not this fork"; exit 1; }
	echo "ok: installed with apk"
else
	# install the app the way the package Makefile lays it out
	docker cp "$app/luasrc/." "$n:/usr/lib/lua/luci/"
	docker cp "$app/root/." "$n:/"
	docker cp "$app/htdocs/." "$n:/www/"
fi
docker create --name "$n-xray" "$xray" >/dev/null
docker cp "$n-xray:/usr/local/bin/xray" "$tmp/xray"
docker rm "$n-xray" >/dev/null
docker cp "$tmp/xray" "$n:/usr/bin/xray"
docker cp tests/openwrt-inside.sh "$n:/root/inside.sh"
docker exec "$n" /bin/sh /root/inside.sh

# the same tunnel test, with the portal config PassWall2 itself generated
docker cp "$n:/tmp/portal.json" "$tmp/portal.json"
docker cp "$n:/tmp/portal.env" "$tmp/portal.env"
PORTAL_DIR="$tmp" PROBE_IMAGE="$image" PROBE_PLATFORM="$platform" sh tests/e2e.sh

if [ "${1:-}" = --ui ]; then
	keep=1
	docker exec "$n" /bin/sh /root/inside.sh ui
	echo "LuCI: http://127.0.0.1:18081/cgi-bin/luci/admin/services/passwall2  (stop with: docker rm -f $n)"
fi
