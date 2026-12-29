#!/bin/bash
# The lomiri-notifications of our 26.04 rootfs (23 December 2026) plus a fix for the "resident" hint: upstream
# only checks that the hint is present, so every Waydroid notification (resident=false) stays on screen.
# Not reported upstream yet. Drop it when the official rootfs has a fix.
set -euo pipefail
HERE=$(cd "$(dirname "$0")/../.." && pwd)
BUILD_DIR=$(realpath "${1:?usage: $0 <empty build directory>}")
SOURCE_SHA=22a2f10edebc33a70b9b6f85275bb0156f9b7633
VERSION='1.4.0+0~20261129094800.29+ubports26.04.1~1.gbp22a2f1+a50resident.1'
# Fixed changelog date: dpkg derives SOURCE_DATE_EPOCH from it.
CHANGELOG_DATE='Tue, 29 Dec 2026 00:00:00 +0000'
[ "$(dpkg --print-architecture)" = arm64 ]
[ "$(. /etc/os-release; printf '%s' "$VERSION_ID")" = 26.04 ]
[ -z "$(ls -A "$BUILD_DIR")" ] || { echo 'E: build directory must be empty' >&2; exit 1; }
git init "$BUILD_DIR/src"
cd "$BUILD_DIR/src"
git remote add origin https://gitlab.com/ubports/development/core/lomiri-notifications.git
git fetch --depth 1 origin "$SOURCE_SHA"
git checkout --detach FETCH_HEAD
[ "$(git rev-parse HEAD)" = "$SOURCE_SHA" ]
# Build against the library versions of the same rootfs.
sudo install -m 0644 "$HERE/scripts/experiments/lomiri-build.preferences" /etc/apt/preferences.d/a50-lomiri-build
sudo apt-get -y --no-install-recommends --allow-downgrades build-dep .
git apply "$HERE/scripts/experiments/lomiri-notifications-resident.patch"
DEBFULLNAME='A50 port build' DEBEMAIL='noreply@example.invalid' \
    dch --force-bad-version --newversion "$VERSION" --distribution UNRELEASED 'Honour the value of the "resident" hint.'
sed -i "0,/^ -- /s/^\( -- .*>  \).*/\1$CHANGELOG_DATE/" debian/changelog
head -6 debian/changelog
# Runs the package's own tests, including the new one, for Qt 5 and Qt 6.
dpkg-buildpackage --build=binary --no-sign -j4 2>&1 | tee "$BUILD_DIR/build.log"
grep -q '100% tests passed' "$BUILD_DIR/build.log"
OUT="$HERE/lomiri-notifications-test"
mkdir -p "$OUT"
cp "$BUILD_DIR"/qml-module-lomiri-notifications_*.deb "$BUILD_DIR/build.log" "$OUT/"
printf 'Source: %s\nVersion: %s\nPhone test: pending\n' "$SOURCE_SHA" "$VERSION" > "$OUT/build.txt"
(cd "$OUT"; sha256sum ./*.deb | tee SHA256SUMS; for p in ./*.deb; do dpkg-deb -f "$p" Package Version Architecture Depends; done | tee runtime-dependencies.txt)
