#!/bin/sh
# Publishes dist/*.apk (from tests/build-apk.sh) as the release the router's App Update tab reads.
# Run from the repo root on a committed and pushed checkout.
set -eu
R=ali2000hos/rahgozar
v=$(sed -n 's/^PKG_VERSION:=//p' luci-app-passwall2/Makefile)
r=$(sed -n 's/^PKG_RELEASE:=//p' luci-app-passwall2/Makefile)
tag=rahgozar-$v-r$r
test -z "$(git status --porcelain)"
test -f "dist/luci-app-passwall2-$v-r$r.apk"
# only our own two packages; dist/ may also hold unpacked upstream dependencies
gh release create "$tag" "dist/luci-app-passwall2-$v-r$r.apk" "dist/luci-i18n-passwall2-fa-$v.apk" -R "$R" --target "$(git rev-parse HEAD)" --latest=false --title "Rahgozar $v-r$r" \
	--notes "نسخهٔ آزمایشی رهگذر، بر پایهٔ PassWall2. بسته‌ها امضا ندارند. / Experimental Rahgozar build based on PassWall2; the APKs are unsigned."
# the updater needs each asset's download URL and sha256 digest, which GitHub knows after the upload
tmp=$(mktemp -d)
gh api "repos/$R/releases/tags/$tag" | python3 -c 'import json,sys; json.dump(json.load(sys.stdin), sys.stdout, indent=1)' > "$tmp/release.json"
test "$(grep -o '"digest": *"sha256:' "$tmp/release.json" | wc -l)" -eq 2
gh release upload "$tag" "$tmp/release.json" -R "$R"
# routers look at the latest release, so it becomes latest only once it is complete
gh release edit "$tag" -R "$R" --latest
rm -rf "$tmp"
