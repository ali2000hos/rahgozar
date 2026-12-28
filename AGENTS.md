# Developing Rahgozar

Read [README](README.md) and [the network model](docs/operations.md) first. Use [RELEASE.md](RELEASE.md) for packaging and publishing. Keep changes on a branch based on the latest Rahgozar code. Check that `tests/reverse.sh` exists before editing. The original upstream snapshot lacks these features.

## Find the right layer

Paths below start in `luci-app-passwall2/`.

| Change | Entry point | Check |
| --- | --- | --- |
| Reverse form | `luasrc/model/cbi/passwall2/client/type/2_xray.lua` | Save and reopen a node. Credentials should persist. |
| Portal generation | `luasrc/passwall2/util_xray.lua` | Inspect gen_reverse, direct REALITY resolution and the blackhole fallback. |
| WAN listener | `root/usr/share/passwall2/app.sh` | Start twice, stop once. Leave no duplicate or stale rahgozar_reverse_* rule. |
| Status and WARP | `luasrc/controller/passwall2.lua`, `luasrc/passwall2/warp.lua`, `luasrc/view/passwall2/` | Use fixtures. Avoid live registrations. Preserve zero bytes in reserved fields. |
| Translation | `po/fa/passwall2.po` | Check RTL labels, mixed English identifiers and narrow screens. |

Preserve UCI keys and package paths across upgrades. Keep reverse nodes in the global instance. Exercise both main and Shunt selection. Reject invalid nodes without silently switching to direct routing. Never put private keys in bridge exports. Use Lua 5.1 and BusyBox-compatible shell.

## Local verification

From the repository root with Git, Python 3 and Docker running Linux containers, run:

```sh
for f in tests/*.sh; do sh -n "$f" || exit 1; done
sh tests/reverse.sh
sh tests/e2e.sh
sh tests/openwrt.sh
sh tests/dns-tproxy.sh
```

The first Docker test parses Lua and checks the generator using Redis. The second runs Xray twice and requests example.com through the bridge. It reads exactly three JSON blocks in [the server guide](docs/reverse-server.md), in order. Update the parser and guide together. The third uses an OpenWrt rootfs and NET_ADMIN. Run only on an isolated development host. Network failures need separate investigation.

The DNS regression test reuses the OpenWrt test image and needs kernel nftables and TPROXY support. Two containers on an internal Docker network simulate a LAN client and router. Distinct local DNS answers verify the fw4 and Xray paths. The test also checks socket ownership, non-DNS UDP and cleanup.

For manual UI review run `UI_PORT=18089 sh tests/openwrt.sh --ui`. Use the printed loopback address and disposable login documented in the script. Remove the named test container using the command printed at exit. Never run openwrt-inside.sh directly on a router.

Before submitting, run `git diff --check`, inspect staged files and describe what changed, test outcomes and remaining hardware gaps. Update Persian instructions and the English overview together. Keep local plans, logs, build outputs and credentials out of Git.
