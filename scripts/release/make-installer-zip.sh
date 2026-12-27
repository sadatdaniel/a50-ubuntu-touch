#!/bin/bash
# Pack a recovery-flashable zip: one file that installs this port end to end.
#
# UBports' own GSI ports ship boot.img + ubuntu.img and tell you to run
# `fastboot flash`. That is not available here: this is a Samsung Exynos
# device, its bootloader is S-Boot, and it has no fastboot mode at all - the
# only way in is Odin (which takes signed Samsung tarballs, not raw images) or
# a custom recovery. TWRP exists and is well tested for the A50, so the
# flashable zip is this port's equivalent of the fastboot sequence, and it
# writes exactly what fastboot would: the boot, dtb and system partitions.
#
#   ./scripts/release/make-installer-zip.sh --out DIR --version 2026-09-06
set -euo pipefail

HERE="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="$HERE/out"; VERSION="$(date -u +%Y-%m-%d)"; MANIFEST=""; VARIANT="release"

while [ $# -gt 0 ]; do
    case "$1" in
        --out)      OUT="$2"; shift 2 ;;
        --version)  VERSION="$2"; shift 2 ;;
        --manifest) MANIFEST="$2"; shift 2 ;;
        --variant)  VARIANT="$2"; shift 2 ;;
        *) echo "E: unknown argument: $1" >&2; exit 2 ;;
    esac
done

# shellcheck disable=SC1091
source "$HERE/deviceinfo"

BOOT="$OUT/boot.img"
ROOTFS="$OUT/rootfs.img"
[ -f "$BOOT" ]   || { echo "E: $BOOT not found - run build-device-tarball.sh" >&2; exit 1; }
[ -f "$ROOTFS" ] || { echo "E: $ROOTFS not found - run build-rootfs-image.sh" >&2; exit 1; }

# Do not publish a partial image or reuse provenance from a different build.
[ -r "$OUT/rootfs-inputs.sha256" ] || { echo 'E: integrated build stamp missing; rebuild the rootfs' >&2; exit 1; }
( cd "$OUT" && sha256sum -c rootfs-inputs.sha256 )
cmp "$OUT/validated-packages.txt" "$HERE/scripts/release/validated-packages.lock"

STAGE="$OUT/.zip"
rm -rf "$STAGE"
mkdir -p "$STAGE/install"
cp -a "$HERE/installer/META-INF" "$STAGE/"
cp -a "$HERE/installer/install/a50-install.sh" "$STAGE/install/"
cp "$BOOT" "$OUT/dtb.img" "$STAGE/install/"

echo "I: compressing the rootfs (this is the slow part)"
# pigz when it is available - the stream is ordinary gzip either way, and the
# phone-side "gzip -dc" cannot tell the difference, but this is a 6 GB file.
gz=gzip; ! command -v pigz >/dev/null 2>&1 || gz=pigz
# In parts: TWRP's unzip loads a whole entry into memory.
"$gz" -9 -c "$ROOTFS" | split -b 128M -d - "$STAGE/install/rootfs.img.gz."
rootfs_bytes=$(stat -c%s "$ROOTFS")
[ $((rootfs_bytes % 1048576)) = 0 ] || { echo "E: rootfs.img is not a whole number of MiB" >&2; exit 1; }

{
    echo "device=${deviceinfo_codename} (${deviceinfo_manufacturer} ${deviceinfo_name})"
    echo "release=${deviceinfo_ubuntu_touch_release}"
    echo "halium=${deviceinfo_halium_version}"
    echo "version=${VERSION}"
    echo "variant=${VARIANT}"
    echo "rootfs_target=system partition"
    echo "rootfs_mib=$((rootfs_bytes / 1048576))"
    echo "rootfs_parts=$(cd "$STAGE/install" && echo rootfs.img.gz.*)"
    echo "boot_bytes=$(stat -c%s "$BOOT")"
    # Which Android system is inside the rootfs. Unpinned this was unknowable
    # after the fact; gsi.lock pins it and build-rootfs-image.sh verifies it.
    sed 's/^[^=]*/\L&/' "$OUT/gsi-source.txt"
    # Which Ubuntu rootfs is inside the image, written by build-rootfs-image.sh.
    # The channel index moves, so this is the only record of the Ubuntu half.
    if [ -r "$OUT/rootfs-source.txt" ]; then
        sed 's/^[^=]*/\L&/' "$OUT/rootfs-source.txt"
    fi
    echo "package_lock_sha256=$(sha256sum "$OUT/validated-packages.txt" | cut -d' ' -f1)"
    if [ -n "$MANIFEST" ] && [ -f "$MANIFEST" ]; then sed 's/^/kernel_/' "$MANIFEST"; fi
} > "$STAGE/install/manifest.txt"

# Hashes of the UNCOMPRESSED artifacts: what the installer verifies is what
# ends up on the partition, not what sat in the zip.
{
    ( cd "$OUT" && sha256sum boot.img dtb.img rootfs.img )
    # The Halium GSI is an INPUT, not something the installer writes, so it is
    # commented out - `sha256sum -c` skips lines beginning with #, and the
    # installer's own lookup matches on exact filenames. It is recorded here
    # because this is where someone goes looking for a hash.
    if [ -r "$OUT/gsi-source.txt" ]; then
        gl() { grep -E "^$1=" "$OUT/gsi-source.txt" | head -1 | cut -d= -f2-; }
        echo "#"
        echo "# input, not installed: Halium GSI build $(gl GSI_BUILD)"
        echo "# $(gl GSI_SHA256)  halium_halium_arm64.tar.xz"
        echo "# $(gl GSI_ANDROID_ROOTFS_SHA256)  var/lib/lxc/android/android-rootfs.img"
        echo "#   the second one is checkable on the running device:"
        echo "#   sha256sum /var/lib/lxc/android/android-rootfs.img"
    fi
} > "$STAGE/install/SHA256SUMS"

cp "$OUT/validated-packages.txt" "$STAGE/install/validated-packages.lock"

SUFFIX=""
[ "$VARIANT" = release ] || SUFFIX="-$VARIANT"
ZIPNAME="ubuntu-touch-${deviceinfo_codename}-${deviceinfo_ubuntu_touch_release}${SUFFIX}-${VERSION}.zip"
rm -f "$OUT/$ZIPNAME"
# The rootfs payload is added with -0: it is already gzipped, and deflating it
# a second time would cost minutes on the build host and save nothing.
(
  cd "$STAGE"
  zip -q -r -9 "$OUT/$ZIPNAME" META-INF install/a50-install.sh \
                               install/manifest.txt install/SHA256SUMS install/validated-packages.lock install/boot.img install/dtb.img
  zip -q -0    "$OUT/$ZIPNAME" install/rootfs.img.gz.*
)
rm -rf "$STAGE"

echo "I: $OUT/$ZIPNAME"
ls -l "$OUT/$ZIPNAME"
sha256sum "$OUT/$ZIPNAME"
