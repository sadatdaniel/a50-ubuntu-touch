#!/bin/bash
# The Messaging app of our 26.04 rootfs with a smaller minimum window height, so that Lomiri can
# fit it above the keyboard (experiment 070). Custom fix: drop it when UBports lowers the value.
set -euo pipefail
HERE=$(cd "$(dirname "$0")/../.." && pwd)
BUILD_DIR=$(realpath "${1:?usage: $0 <empty build directory>}")
SOURCE_SHA=a2d7a66b8a82ffd02f14bcf69a9960c2b85d90ec
VERSION='2.1.1+0~20261109205846.103+ubports26.04.1~1.gbpa2d7a6+a50minheight.1'
# Fixed changelog date: dpkg derives SOURCE_DATE_EPOCH from it.
CHANGELOG_DATE='Tue, 29 Dec 2026 00:00:00 +0000'
[ "$(dpkg --print-architecture)" = arm64 ]
[ "$(. /etc/os-release; printf '%s' "$VERSION_ID")" = 26.04 ]
[ -z "$(ls -A "$BUILD_DIR")" ] || { echo 'E: build directory must be empty' >&2; exit 1; }
git init "$BUILD_DIR/app"
cd "$BUILD_DIR/app"
git remote add origin https://gitlab.com/ubports/development/core/lomiri-messaging-app.git
git fetch --depth 1 origin "$SOURCE_SHA"
git checkout --detach FETCH_HEAD
[ "$(git rev-parse HEAD)" = "$SOURCE_SHA" ]
sudo apt-get -y --no-install-recommends build-dep .
git apply "$HERE/scripts/experiments/messaging-minimum-height.patch"
DEBFULLNAME='A50 port build' DEBEMAIL='noreply@example.invalid' \
    dch --force-bad-version --newversion "$VERSION" --distribution UNRELEASED 'Lower the minimum window height so the message field stays above the keyboard.'
sed -i "0,/^ -- /s/^\( -- .*>  \).*/\1$CHANGELOG_DATE/" debian/changelog
head -6 debian/changelog
DEB_BUILD_OPTIONS=nocheck dpkg-buildpackage --build=binary --no-sign -j4
OUT="$HERE/messaging-test"
mkdir -p "$OUT"
cp "$BUILD_DIR"/lomiri-messaging-app_*.deb "$OUT/"
printf 'Messaging app source: %s\nVersion: %s\nPhone test: pending\n' "$SOURCE_SHA" "$VERSION" > "$OUT/build.txt"
dpkg-query -W > "$OUT/build-dependencies.txt"
(cd "$OUT"; sha256sum ./*.deb | tee SHA256SUMS; for p in ./*.deb; do dpkg-deb -f "$p" Package Version Architecture Depends; done > runtime-dependencies.txt)
