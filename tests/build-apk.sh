#!/bin/sh
# Builds luci-app-passwall2 and its Persian translation as apk packages with the official OpenWrt
# SDK, into dist/. Run from the repo root. The first run fetches the feeds (10+ minutes on an ARM
# Mac); the container is kept (stopped), so later runs take about a minute. Reset: docker rm -f rahgozar-sdk
set -eu
sdk=openwrt/sdk:x86-64-25.12.7
n=rahgozar-sdk

if ! docker inspect "$n" >/dev/null 2>&1; then
	docker run -d --platform linux/amd64 --name "$n" "$sdk" sh -c 'while :; do sleep 3600; done' >/dev/null
fi
docker start "$n" >/dev/null
trap 'docker stop -t 1 "$n" >/dev/null' EXIT

# The app is plain Lua and shell (arch "noarch"), so only the host tools luci.mk needs are compiled;
# NO_DEPS keeps the SDK from cross-compiling every runtime dependency.
tar -cf - luci-app-passwall2 | docker exec -i "$n" sh -c 'rm -rf /tmp/src && mkdir /tmp/src && tar -xf - -C /tmp/src'
docker exec "$n" bash -ec '
cd /builder
if [ ! -f .ready ]; then
	sed -e "s|git\.openwrt\.org/feed|github.com/openwrt|; s|git\.openwrt\.org/project|github.com/openwrt|; s|git\.openwrt\.org/openwrt|github.com/openwrt|" \
		feeds.conf.default | grep -E " (base|packages|luci) " > feeds.conf
	echo "src-link passwall /tmp/src" >> feeds.conf
	./scripts/feeds update -a >/tmp/feeds.log
	./scripts/feeds install luci-base >>/tmp/feeds.log
	./scripts/feeds install -p passwall luci-app-passwall2 >>/tmp/feeds.log
	printf "%s\n" "# CONFIG_ALL is not set" "# CONFIG_ALL_NONSHARED is not set" "# CONFIG_ALL_KMODS is not set" \
		"# CONFIG_SIGNED_PACKAGES is not set" CONFIG_LUCI_LANG_fa=y CONFIG_PACKAGE_luci-app-passwall2=m > .config
	make defconfig >/dev/null
	make package/feeds/luci/luci-base/host/compile -j1 >/tmp/host.log 2>&1 || { tail -30 /tmp/host.log; exit 1; }
	touch .ready
fi
rm -rf bin/packages/*/passwall
make package/feeds/passwall/luci-app-passwall2/{clean,compile} NO_DEPS=1 -j1 >/tmp/build.log 2>&1 || { tail -30 /tmp/build.log; exit 1; }
rm -rf /tmp/out && mkdir /tmp/out && cp bin/packages/*/passwall/*.apk /tmp/out/
'
mkdir -p dist
docker cp "$n:/tmp/out/." dist/
ls -l dist
