#!/bin/bash
# The Lomiri of our 26.04 rootfs (23 December 2026) plus UBports' open fix for Restart/Power off,
# https://gitlab.com/ubports/development/core/lomiri/-/merge_requests/387 (882b622e).
# Drop it when the official rootfs has the fix.
set -euo pipefail
HERE=$(cd "$(dirname "$0")/../.." && pwd)
BUILD_DIR=$(realpath "${1:?usage: $0 <empty build directory>}")
SOURCE_SHA=bc4949e31280d2c37c65954dfb9002de098e067c
VERSION='0.6.90+0~20261221160555.570+ubports26.04.1~1.gbpbc4949+a50mr387.1'
# Fixed changelog date: dpkg derives SOURCE_DATE_EPOCH from it.
CHANGELOG_DATE='Mon, 28 Dec 2026 00:00:00 +0000'
[ "$(dpkg --print-architecture)" = arm64 ]
[ "$(. /etc/os-release; printf '%s' "$VERSION_ID")" = 26.04 ]
[ -z "$(ls -A "$BUILD_DIR")" ] || { echo 'E: build directory must be empty' >&2; exit 1; }
git init "$BUILD_DIR/lomiri"
cd "$BUILD_DIR/lomiri"
git remote add origin https://gitlab.com/ubports/development/core/lomiri.git
git fetch --depth 1 origin "$SOURCE_SHA"
git checkout --detach FETCH_HEAD
[ "$(git rev-parse HEAD)" = "$SOURCE_SHA" ]
# Build against the library versions of the same rootfs; the archive has newer ones (QtMir without Mir 1).
sudo install -m 0644 "$HERE/scripts/experiments/lomiri-build.preferences" /etc/apt/preferences.d/a50-lomiri-build
sudo apt-get -y --no-install-recommends --allow-downgrades build-dep .
git apply "$HERE/scripts/experiments/lomiri-mr387.patch"
DEBFULLNAME='A50 port build' DEBEMAIL='noreply@example.invalid' \
    dch --force-bad-version --newversion "$VERSION" --distribution UNRELEASED 'Backport lomiri!387: fix crashes on logout and shutdown.'
sed -i "0,/^ -- /s/^\( -- .*>  \).*/\1$CHANGELOG_DATE/" debian/changelog
head -6 debian/changelog
DEB_BUILD_OPTIONS=nocheck dpkg-buildpackage --build=binary --no-sign -j4
# UBports' own tests for the two changed parts; the full suite is not run.
make -C obj-aarch64-linux-gnu testTopLevelWindowModel xvfbtestGlobalShortcut 2>&1 | tee "$BUILD_DIR/tests.txt"
grep -c '^PASS' "$BUILD_DIR/tests.txt"
if grep -E '^FAIL!' "$BUILD_DIR/tests.txt"; then exit 1; fi
OUT="$HERE/lomiri-restart-test"
mkdir -p "$OUT"
cp "$BUILD_DIR"/lomiri_*.deb "$BUILD_DIR"/lomiri-common_*.deb "$BUILD_DIR"/lomiri-greeter_*.deb \
   "$BUILD_DIR"/lomiri-qt5-mir2_*.deb "$BUILD_DIR/tests.txt" "$OUT/"
printf 'Lomiri source: %s\nFix: lomiri!387 at 882b622e346494e62584aa8baf789b8db07d0398\nVersion: %s\nPhone test: pending\n' \
    "$SOURCE_SHA" "$VERSION" > "$OUT/build.txt"
dpkg-query -W > "$OUT/build-dependencies.txt"
(cd "$OUT"; sha256sum ./*.deb | tee SHA256SUMS; for p in ./*.deb; do dpkg-deb -f "$p" Package Version Architecture Depends; done > runtime-dependencies.txt)
