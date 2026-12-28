# Releasing Rahgozar

This checklist prepares a candidate. Publishing, changing visibility and installing on a router are separate decisions. Never overwrite an existing release or tag.

## 1. Freeze the candidate

- Verify the repository, approved branch, exact commit and clean checkout using `git remote -v`, `git status --short --branch` and `git rev-parse HEAD`. Check the candidate includes Reverse support and both operator guides.
- Read PKG_VERSION and PKG_RELEASE in `luci-app-passwall2/Makefile`. Increment the package revision for changed package contents. Use a distinct tag such as `rahgozar-26.12.1-r6` only if unused. The translation filename may omit the revision.
- Review the full history and attachments for secrets before any visibility change. Removing a tracked file leaves its history intact. Confirm independent branding in LuCI, version information and update notices against [BRANDING.md](BRANDING.md). Keep upstream attribution and GPL source available.
- Run every check in [AGENTS.md](AGENTS.md). Record the commit, tool versions and outcomes.

## 2. Build and verify

Use a fresh checkout and dedicated Docker host. The SDK helper reuses a container named rahgozar-sdk and caches feeds. Record SDK image digest and feed revisions. Avoid sharing the container between concurrent builds.

```sh
set -eu
test ! -e dist
sh tests/build-apk.sh
(cd dist && shasum -a 256 ./*.apk > SHA256SUMS && shasum -a 256 -c SHA256SUMS)
```

Expect one application APK and one Persian language APK. Inspect package metadata and contents. In a separate staging directory combine copies with the matching OpenWrt test architecture dependencies from [installation](docs/install.md). Run `PKGS=/absolute/path/to/staging sh tests/openwrt.sh`. This harness supplies a pinned Xray. Verify the actual installed core separately.

## 3. Decide and publish

- Test on a recoverable device before claiming hardware support. Record fresh install, upgrade, router reboot, WAN ingress, TCP/UDP from LAN, DNS, TProxy, bridge loss, reconnect, firewall cleanup and rollback. Flag unverified combinations as experimental.
- Draft release notes in Persian and English. Include the commit, supported target, required Xray, WAN port behavior, replacement of upstream packages, unsigned APK warning, migration, known gaps and rollback instructions.
- Attach only verified project packages, checksums and corresponding source or an exact source link. Never bundle router backups or unrelated feed archives. Checksums detect corruption. They do not authenticate a publisher.
- `sh tests/release.sh` publishes `dist/` as the latest release with `release.json`, which the App Update tab reads. Keep it a normal release (not a prerelease or draft) and use the `rahgozar-VERSION-rN` tag form.
- After explicit publication approval, tag the verified commit and publish the reviewed draft. Download the assets again and check hashes. For a regression, warn users, point to the last verified version and ship a new revision.
