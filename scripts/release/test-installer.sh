#!/bin/bash
# Run the zip's installer with the tools of a real recovery image (its own shell,
# unzip, dd, awk ... under qemu) against loop-device partitions. No phone needed.
#
#   test-installer.sh RECOVERY.IMG [REAL.ZIP]
#
# Without REAL.ZIP: a small zip, every refusal and both storage layouts.
# With REAL.ZIP: one full install of that zip, then a filesystem check.
# Needs root, loop devices, arm64 binfmt, zip, xz, lz4/cpio: use the build container.
set -euo pipefail
HERE=$(cd "$(dirname "$0")/../.." && pwd)
RECOVERY=$(realpath "${1:?usage: $0 RECOVERY.IMG [REAL.ZIP]}")
REAL=${2:+$(realpath "$2")}
W=$(mktemp -d "${WORK:-/tmp}/a50-installer-test.XXXXXX"); R=$W/root; LOOPS=()
cleanup() {
    for m in "$R/data" "$R/proc" "$R/sys" "$R/dev"; do umount -l "$m" 2>/dev/null || true; done
    for l in "${LOOPS[@]}"; do losetup -d "$l" 2>/dev/null || true; done  # freed when this shell exits
    rm -rf "$W"
}
trap cleanup EXIT

# A container only has the loop nodes that existed when it started.
for i in $(seq 0 63); do [ -e "/dev/loop$i" ] || mknod "/dev/loop$i" b 7 "$i"; done
mkdir -p "$R" "$W/img"
python3 - "$RECOVERY" "$W/ramdisk" <<'PY'
import struct, sys
d = open(sys.argv[1], "rb").read()
k, _, r = struct.unpack("<3I", d[8:20]); page = struct.unpack("<I", d[36:40])[0]
o = page + (k + page - 1) // page * page
open(sys.argv[2], "wb").write(d[o:o + r])
PY
gzip -dc "$W/ramdisk" > "$W/cpio" 2>/dev/null || xz -dc "$W/ramdisk" > "$W/cpio"
(cd "$R" && cpio -idm --quiet < "$W/cpio")
mkdir -p "$R"/{proc,sys,dev,data,tmp,zip}
mount -t proc proc "$R/proc"; mount --bind /sys "$R/sys"; mount -t tmpfs tmpfs "$R/dev"
mkdir -p "$R/dev/block/by-name"
for n in null zero urandom; do cp -a "/dev/$n" "$R/dev/"; done
# getprop needs Android's property service; the bootloader string is the only one used.
rm -f "$R/system/bin/getprop"
printf '#!/system/bin/sh\ncat /bootloader\n' > "$R/system/bin/getprop"; chmod 755 "$R/system/bin/getprop"

part() { # NAME SIZE: (re)create a partition and point by-name at it
    rm -f "$W/img/$1"; truncate -s "$2" "$W/img/$1"
    local l fd; l=$(losetup --show -f "$W/img/$1"); LOOPS+=("$l")
    exec {fd}<"$l"  # toybox umount frees loop devices; an open handle keeps this one
    cp -a "$l" "$R/dev/block/$(basename "$l")"
    ln -sfn "/dev/block/$(basename "$l")" "$R/dev/block/by-name/$1"
    eval "$1_loop=$l"
}
vendor() { # ANDROID_RELEASE [BUILD]
    mkdir -p "$W/v"; printf 'ro.vendor.build.version.release=%s\nro.vendor.build.version.incremental=%s\n' "$1" "${2:-A505FDDS9CWA2}" > "$W/v/build.prop"
    part vendor 8M; mkfs.ext4 -qF -d "$W/v" "$vendor_loop"
}
run() { # LABEL EXPECT(ok|text of the refusal)
    local rc=0
    chroot "$R" /system/bin/sh -c "PATH=/sbin:/system/bin; export PATH ${DRY:+A50_DRYRUN=1}; rm -rf /tmp/a50-install
        sh /zip/META-INF/com/google/android/update-binary 3 9 /zip/test.zip" > "$W/log" 2>&1 9> "$R/tmp/ui" || rc=$?
    cat "$R/tmp/ui" >> "$W/log"
    if [ "$2" = ok ]; then [ "$rc" = 0 ] || { cat "$W/log"; echo "FAIL $1 (rc $rc)"; exit 1; }
    else [ "$rc" != 0 ] && grep -q "$2" "$W/log" || { cat "$W/log"; echo "FAIL $1 (rc $rc, wanted: $2)"; exit 1; }; fi
    echo "ok   $1"
}
hash_of() { head -c "$2" "$1" | sha256sum | cut -d' ' -f1; }
state() { hash_of "$boot_loop" 57671680; hash_of "$dtb_loop" 8388608; hash_of "$system_loop" 1048576; }
untouched() { sync; [ "$(state)" = "$BEFORE" ] || { echo "FAIL $1: something was written"; exit 1; }; }

echo A505FDDS9CVJ1 > "$R/bootloader"
part boot 57671680; part dtb 8388608; vendor 11
part userdata 256M; mkfs.ext4 -qF "$userdata_loop"; mount "$userdata_loop" "$R/data"
echo keep > "$R/data/user-file"

if [ -n "$REAL" ]; then
    # ponytail: the container's /tmp is not the phone's RAM disk, so memory use is not measured here.
    part system 5557452800
    ln "$REAL" "$R/zip/test.zip" 2>/dev/null || cp "$REAL" "$R/zip/test.zip"
else
    mkdir -p "$W/out"; head -c 53825536 /dev/urandom > "$W/out/boot.img"
    # Mostly random, so it does not compress below one 128 MiB part.
    head -c 135M /dev/urandom > "$W/out/rootfs.img"; truncate -s 160M "$W/out/rootfs.img"
    cp "$HERE/overlay/partitions/dtb.img" "$W/out/"
    cp "$HERE/scripts/release/validated-packages.lock" "$W/out/validated-packages.txt"
    echo UBUNTU_ROOTFS_URL=test > "$W/out/rootfs-source.txt"; echo GSI_BUILD=test > "$W/out/gsi-source.txt"
    (cd "$W/out" && sha256sum rootfs.img boot.img dtb.img > rootfs-inputs.sha256)
    bash "$HERE/scripts/release/make-installer-zip.sh" --out "$W/out" --version test > /dev/null
    mv "$W"/out/*.zip "$R/zip/test.zip"
    part system 5557452800
fi
mkdir -p "$R/zip/META-INF"
(cd "$R/zip" && unzip -qo test.zip 'META-INF/*' install/SHA256SUMS)
want() { awk -v n="$1" '$2 == n {print $1}' "$R/zip/install/SHA256SUMS"; }
installed() { # LABEL
    sync
    [ "$(hash_of "$boot_loop" 53825536)" = "$(want boot.img)" ] || { echo "FAIL $1: boot differs"; exit 1; }
    [ "$(hash_of "$dtb_loop" 8388608)" = "$(want dtb.img)" ] || { echo "FAIL $1: dtb differs"; exit 1; }
    [ "$(cat "$R/data/user-file")" = keep ] || { echo "FAIL $1: user data changed"; exit 1; }
}

if [ -n "$REAL" ]; then
    run 'full install of the real zip' ok; installed real
    [ "$(hash_of "$system_loop" 5557452800)" = "$(want rootfs.img)" ] || { echo 'FAIL: system differs'; exit 1; }
    e2fsck -fn "$system_loop" > "$W/fsck" 2>&1 || { cat "$W/fsck"; exit 1; }
    tail -1 "$W/fsck"; cat "$R/tmp/ui" | sed -n 's/^ui_print \(..*\)/  | \1/p'
    exit 0
fi
IMG=167772160
BEFORE=$(state)
DRY=1 run 'dry run writes nothing' ok; untouched dry
for m in A505FNXXS9CVJ1 A505GUBS9CVJ1 ''; do echo "$m" > "$R/bootloader"; run "refuses model '$m'" 'only for the SM-A505F'; untouched model; done
echo A505FDDS9CVJ1 > "$R/bootloader"
vendor 10; run 'refuses Android 10 vendor' "needs Samsung's Android 11"; untouched vendor
vendor 11 eng.build.20250319; run "refuses another ROM's vendor" "not Samsung's"; untouched vendor; vendor 11
mkdir -p "$R/data/system/users"; run 'refuses Android data' 'still holds an Android'; untouched data; rm -r "$R/data/system"
touch "$R/data/ubuntu.img"; run 'refuses the September layout' 'September test build'; untouched old; rm "$R/data/ubuntu.img"
cp "$R/zip/test.zip" "$W/good.zip"
printf X | dd of="$R/zip/test.zip" bs=1 seek=100000000 conv=notrunc status=none
run 'refuses a damaged download' 'damaged'; untouched damaged; cp "$W/good.zip" "$R/zip/test.zip"
umount "$R/data"; run 'refuses an unmounted /data' '/data is not mounted'; untouched nodata; mount "$userdata_loop" "$R/data"
part system 104857600; BEFORE=$(state)
run 'refuses a system partition that is too small' 'too small'; untouched small
for size in 5557452800 5976883200; do
    part system "$size"; run "installs on a $size byte system partition" ok; installed "$size"
    [ "$(hash_of "$system_loop" $IMG)" = "$(want rootfs.img)" ] || { echo 'FAIL: system differs'; exit 1; }
done
mkfs.ext4 -qF "$system_loop"; mkdir -p "$R/mnt"
chroot "$R" /system/bin/mount -t ext4 /dev/block/by-name/system /mnt 2>/dev/null
run 'unmounts a mounted system partition first' ok; installed mounted
run 'installs again over itself and keeps user data' ok; installed again
echo 'PASS: installer checks and writes with the tools of this recovery'
