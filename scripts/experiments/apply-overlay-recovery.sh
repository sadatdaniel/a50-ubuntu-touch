#!/bin/sh
# Apply the overlay half of a device tarball from recovery (root ADB), and drop
# the unit copies that earlier tarballs shipped in /etc/systemd: the initramfs
# keeps those on userdata forever, where they would hide the new ones.
# Usage: apply-overlay-recovery.sh SYSTEM_TAR SHA256 SYSTEM_MOUNT DATA_MOUNT
#   SYSTEM_TAR  uncompressed tar of the tarball's system/ directory
# Undo: tar -xf DATA_MOUNT/a50-ota-test/overlay-before.tar -C / (paths absolute,
# mounts at the same places), then remove the files in overlay-added.txt.
set -eu
tar=$1 want=$2 sys=$3 data=$4
die() { echo "E: $*" >&2; exit 1; }
[ "$(sha256sum "$tar" | cut -d ' ' -f1)" = "$want" ] || die "tar hash is not $want"
[ -f "$sys/usr/share/a50-release/validated-packages.lock" ] || die "$sys is not an A50 rootfs"
[ -d "$data/system-data/etc/systemd/system" ] || die "$data has no system-data"
bak=$data/a50-ota-test/overlay-before.tar added=$data/a50-ota-test/overlay-added.txt
[ ! -e "$bak" ] || die "$bak exists; move it away first"
mkdir -p "$data/a50-ota-test"
old="system/a50-audio-hidl-compat.service
system/a50-audio-route.service
system/a50-container-prepare.service
system/a50-enable-autosuspend.service
system/a50-gnss-unblock.service
system/biometryd.service.d/50-a50-permissions.conf
system/dpkg-db-backup.service.d/a50-readonly.conf
system/lomiri-location-service.service.d/50-a50-permissions.conf
system/lxc-android-config.service.d/50-a50-container-prepare.conf
system/multi-user.target.wants/a50-audio-hidl-compat.service
system/multi-user.target.wants/a50-audio-route.service
system/multi-user.target.wants/a50-gnss-unblock.service
system/repowerd.service.wants/a50-enable-autosuspend.service
user/lomiri-indicators.target.wants/ayatana-indicator-datetime.service
user/pulseaudio.service.d/zz-a50-hybris.conf"
exists() { [ -e "$1" ] || [ -L "$1" ]; }
list=$data/a50-ota-test/overlay-list.txt
: > "$list"; : > "$added"
for r in "$sys/etc/systemd" "$data/system-data/etc/systemd"; do
    for f in $old; do ! exists "$r/$f" || echo "$r/$f" >> "$list"; done
done
tar -tf "$tar" | grep -v '/$' | while read -r f; do
    f=${f#system/}
    if exists "$sys/$f"; then echo "$sys/$f"; else echo "$sys/$f" >> "$added"; fi
done >> "$list"
tar -cf "$bak" -T "$list"
[ "$(tar -tf "$bak" | grep -c .)" = "$(grep -c . "$list")" ] || die "backup incomplete"
for r in "$sys/etc/systemd" "$data/system-data/etc/systemd"; do
    for f in $old; do rm -f "$r/$f"; done
done
t=$sys/.a50-overlay-tmp
rm -rf "$t"; mkdir "$t"
tar -xf "$tar" -C "$t"
cp -a "$t/system/." "$sys/"
rm -rf "$t"
[ "$(readlink "$sys/usr/lib/systemd/system/multi-user.target.wants/a50-gnss-unblock.service")" = ../a50-gnss-unblock.service ] || die "startup link missing after copy"
sync
echo "overlay applied; $(grep -c . "$list") files backed up to $bak, $(grep -c . "$added" || true) added"
