#!/sbin/sh
# The actual install, sourced by update-binary with $ZIP and ui_print/abort in
# scope. Kept separate so it can be read, reviewed and dry-run on its own:
#
#   A50_DRYRUN=1 A50_ZIP=/path/to.zip sh install/a50-install.sh
#
# Every check runs before the first write, and every write is read back.
# scripts/release/test-installer.sh runs this with the tools of a real recovery.

: "${ZIP:=${A50_ZIP:-}}"
: "${DRYRUN:=${A50_DRYRUN:-}}"
: "${TMP:=/tmp/a50-install}"
umask 077
mkdir -p "$TMP"

# Standalone / dry-run: update-binary normally supplies these.
if ! command -v ui_print >/dev/null 2>&1; then
    ui_print() { echo "$1"; }
    abort() { echo "!! $1" >&2; exit 1; }
fi

BOOT_PARTITION_BYTES=57671680
TESTED_VENDOR=A505FDDS9CWA2

find_part() {
    for base in /dev/block/by-name /dev/block/bootdevice/by-name \
                /dev/block/platform/*/by-name /dev/disk/by-partlabel; do
        [ -e "$base/$1" ] && { readlink -f "$base/$1"; return 0; }
    done
    return 1
}
# Sizes stay in 512-byte sectors or MiB: a recovery shell may only have 32-bit
# arithmetic, and the system image is larger than 4 GiB.
sectors_of() { cat "/sys/class/block/$(basename "$1")/size" 2>/dev/null; }
manifest() { awk -F= -v k="$1" '$1 == k {print $2}' "$TMP/install/manifest.txt"; }
sum_of() { awk -v name="$1" '$2 == name || $2 == "*" name {print $1}' "$TMP/install/SHA256SUMS"; }
prop() { awk -F= -v k="$1" '$1 == k {print $2; exit}' "$2" 2>/dev/null; }
# A recovery may name a partition by its link or its real device.
mounts_of() {
    while read -r dev dir rest; do
        [ "$(readlink -f "$dev" 2>/dev/null)" = "$1" ] && echo "$dir"
    done < /proc/mounts
}
# The payload is split because AOSP's unzip (TWRP) loads a whole entry into memory.
system_image() {
    for part in $(manifest rootfs_parts); do unzip -p "$ZIP" "install/$part" || return 1; done | gzip -dc
}

# --- 1. is this the right phone? -------------------------------------------
# The bootloader version starts with the model. ro.product.* is the recovery's own.
bootloader=$(getprop ro.boot.bootloader 2>/dev/null)
case "$bootloader" in
    A505FN*|A505FM*) model_ok= ;;
    A505F*)          model_ok=1 ;;
    *)               model_ok= ;;
esac
[ -n "$model_ok" ] || abort "this build is only for the SM-A505F.
       This phone's bootloader is '${bootloader:-unknown}'. Other A50 models are untested."

BOOT_DEV=$(find_part boot)       || abort "no boot partition found - is this an A50?"
DTB_DEV=$(find_part dtb)         || abort "no dtb partition found - is this an A50?"
SYSTEM_DEV=$(find_part system)   || abort "no system partition found"
VENDOR_DEV=$(find_part vendor)   || abort "no vendor partition found"
DATA_DEV=$(find_part userdata)   || abort "no userdata partition found"
boot_sectors=$(sectors_of "$BOOT_DEV"); system_sectors=$(sectors_of "$SYSTEM_DEV")
data_sectors=$(sectors_of "$DATA_DEV")
[ -n "$boot_sectors" ] && [ -n "$system_sectors" ] || abort "cannot read the partition sizes"
ui_print "phone     SM-A505F ($bootloader)"
ui_print "boot      $BOOT_DEV ($((boot_sectors / 2048)) MiB)"
ui_print "system    $SYSTEM_DEV ($((system_sectors / 2048)) MiB)"
ui_print "userdata  $DATA_DEV ($((${data_sectors:-0} / 2097152)) GiB)"

[ "$boot_sectors" -eq $((BOOT_PARTITION_BYTES / 512)) ] || abort "the boot partition is not $BOOT_PARTITION_BYTES bytes.
       That is not an SM-A505F, or the partition table has been changed."

# --- 2. what this zip holds, and does it fit this phone's storage layout? ---
unzip -o "$ZIP" install/SHA256SUMS install/manifest.txt -d "$TMP" >/dev/null 2>&1
[ -f "$TMP/install/SHA256SUMS" ] && [ -f "$TMP/install/manifest.txt" ] \
    || abort "this zip has no SHA256SUMS or manifest"
BOOT_SHA=$(sum_of boot.img); DTB_SHA=$(sum_of dtb.img); ROOTFS_SHA=$(sum_of rootfs.img)
rootfs_mib=$(manifest rootfs_mib)
[ -n "$BOOT_SHA" ] && [ -n "$DTB_SHA" ] && [ -n "$ROOTFS_SHA" ] && [ -n "$rootfs_mib" ] && [ -n "$(manifest rootfs_parts)" ] \
    || abort "the manifest of this zip is incomplete"
ui_print " "
ui_print "Build:"
while read -r line; do ui_print "  $line"; done < "$TMP/install/manifest.txt"
ui_print " "
[ "$((system_sectors / 2048))" -ge "$rootfs_mib" ] || abort "the system partition is too small:
       this build needs $rootfs_mib MiB, this phone has $((system_sectors / 2048)) MiB."

# --- 3. Samsung's Android 11 vendor partition stays, so it must be there -----
vendor_dir=$(mounts_of "$VENDOR_DEV" | head -n 1)
if [ -z "$vendor_dir" ]; then
    vendor_dir=$TMP/vendor; mkdir -p "$vendor_dir"
    mount -t ext4 -o ro "$VENDOR_DEV" "$vendor_dir" || abort "cannot read the vendor partition"
fi
vendor_release=$(prop ro.vendor.build.version.release "$vendor_dir/build.prop")
vendor_build=$(prop ro.vendor.build.version.incremental "$vendor_dir/build.prop")
[ "$vendor_dir" != "$TMP/vendor" ] || umount "$vendor_dir"
[ "$vendor_release" = 11 ] || abort "this port needs Samsung's Android 11 firmware.
       The vendor partition reports Android '${vendor_release:-unknown}'.
       Install stock Android 11 with Odin first, then this zip."
# Samsung's build number, not the fingerprint: other ROMs copy Samsung's fingerprint.
case "$vendor_build" in
    A505F*) ;;
    *) abort "the vendor partition is not Samsung's ('${vendor_build:-unknown}').
       Another ROM replaced it. Install stock Android 11 with Odin first, then this zip." ;;
esac
ui_print "vendor: Android 11, ${vendor_build:-unknown build}"
[ "$vendor_build" = "$TESTED_VENDOR" ] || ui_print "  note: only $TESTED_VENDOR has been tested"

# --- 4. /data: readable, and not Android's ----------------------------------
mount /data >/dev/null 2>&1
grep -q " /data " /proc/mounts || abort "/data is not mounted.
       Stock Android encrypts it. Wipe > Format Data (type 'yes'), then run
       this zip again. That erases the phone - back it up first."
if [ -d /data/system/users ] || [ -e /data/system/packages.xml ]; then
    abort "/data still holds an Android installation.
       Wipe > Format Data first. Installing over it leaves Android's
       encryption policy in place and Ubuntu Touch will not boot."
fi
if [ -e /data/ubuntu.img ] || [ -e /data/rootfs.img ]; then
    abort "/data holds a 2026 September test build of this port.
       It used another layout. Wipe > Format Data first."
fi

# --- 5. check the whole download before touching anything -------------------
ui_print " "
ui_print "Checking the download (about a minute)..."
check_image() { # NAME DEVICE SHA256
    unzip -o "$ZIP" "install/$1.img" -d "$TMP" >/dev/null 2>&1 || abort "no install/$1.img in this zip"
    [ "$(stat -c%s "$TMP/install/$1.img")" -le $(($(sectors_of "$2") * 512)) ] || abort "$1.img is larger than the partition"
    [ "$(sha256sum < "$TMP/install/$1.img" | awk '{print $1}')" = "$3" ] \
        || abort "$1.img in the zip is damaged. Download it again."
}
check_image dtb "$DTB_DEV" "$DTB_SHA"
check_image boot "$BOOT_DEV" "$BOOT_SHA"
[ "$(system_image | sha256sum | awk '{print $1}')" = "$ROOTFS_SHA" ] \
    || abort "the system image in the zip is damaged. Download it again."
ui_print "  download is complete and undamaged"

if [ -n "$DRYRUN" ]; then
    rm -rf "$TMP"
    ui_print "Dry run: every check passed, nothing was written."
    exit 0
fi

# --- 6. system --------------------------------------------------------------
ui_print " "
ui_print "Writing Ubuntu Touch to the system partition..."
for m in $(mounts_of "$SYSTEM_DEV"); do umount "$m"; done
[ -z "$(mounts_of "$SYSTEM_DEV")" ] || abort "the system partition is in use. Reboot to recovery and try again."
# cat, not dd: under qemu TWRP's dd fails with "Bad address" on a short read.
system_image | cat > "$SYSTEM_DEV"
sync
# Read from flash, not from the cache that was just filled.
echo 3 > /proc/sys/vm/drop_caches 2>/dev/null
ui_print "  reading it back..."
[ "$(dd if="$SYSTEM_DEV" bs=1048576 count="$rootfs_mib" 2>/dev/null | sha256sum | awk '{print $1}')" = "$ROOTFS_SHA" ] \
    || abort "the system partition does NOT match what was written.
       Do not reboot to system. Install this zip again."
ui_print "  system verified"

# --- 7. dtb, and boot last: until here the old kernel is still in place ------
# The bootloader reads the kernel's device tree from its own partition.
write_image() { # NAME DEVICE SHA256
    ui_print " "
    ui_print "Writing the $1 image..."
    cat "$TMP/install/$1.img" > "$2"
    sync
    echo 3 > /proc/sys/vm/drop_caches 2>/dev/null
    [ "$(head -c "$(stat -c%s "$TMP/install/$1.img")" "$2" | sha256sum | awk '{print $1}')" = "$3" ] \
        || abort "the $1 partition does NOT match what was written.
       Do not reboot to system. Install this zip again."
    ui_print "  $1 verified"
}
write_image dtb "$DTB_DEV" "$DTB_SHA"
write_image boot "$BOOT_DEV" "$BOOT_SHA"

# --- 8. debug image: ask usb-moded for developer mode -----------------------
# /usr/libexec/force-adb, in the rootfs, honours /userdata/.force-ssh. The
# phablet user has no password until the wizard runs, which otherwise makes
# force-adb turn ADB off.
if [ "$(manifest variant)" = devel ]; then
    : > /data/.force-ssh
    sync
    ui_print " "
    ui_print "THIS IS THE DEBUG IMAGE."
    ui_print "  SSH is on, root's password is 1234, adb host-key"
    ui_print "  verification is off. Anyone who can reach this phone"
    ui_print "  can be root on it."
fi
rm -rf "$TMP"

ui_print " "
ui_print "Done. Reboot to System."
ui_print "If TWRP offers to install its app, choose 'Do not install'."
ui_print "The first start takes 2-5 minutes."
ui_print " "
exit 0
