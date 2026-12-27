#!/bin/bash
# The rootfs changes every A50 build makes on top of the official UBports rootfs,
# shared by the full image (build-rootfs-image.sh) and the OTA rootfs tarball
# (build-ota-rootfs.sh) so both carry exactly the same validated fixes.
# Usage: finalize-rootfs.sh OFFLINE_ROOT PACKAGE_BUNDLE   (env: NO_COMPAT, DEVEL)
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=${1:?usage: $0 OFFLINE_ROOT PACKAGE_BUNDLE}
BUNDLE=${2:?usage: $0 OFFLINE_ROOT PACKAGE_BUNDLE}

# Native, versioned fixes; dependency/maintainer-script failures abort.
bash "$HERE/install-validated-packages.sh" "$ROOT" "$BUNDLE"

# UBports' daily of 26 December 2026 had a lomiri built against an older qtmir: the phone
# booted to a login screen and no shell (069). Refuse a rootfs whose shell cannot load.
links=$(chroot "$ROOT" ldd -r /usr/bin/lomiri 2>&1) || { echo "E: cannot check lomiri: $links" >&2; exit 1; }
if grep -E 'undefined symbol|not found' <<< "$links" >&2; then
    echo "E: lomiri cannot start in this rootfs; use another daily (--rootfs-url)" >&2; exit 1
fi

# Ubuntu 26.04 renamed libxml2's SONAME, which stops the preinstalled OpenStore
# and Morph from starting at all. Co-install the old one. NO_COMPAT skips it.
if [ -z "${NO_COMPAT:-}" ]; then
    "$HERE/add-openstore-compat.sh" "$ROOT"
fi

# Upstream's cgroup probe contains an NBSP before `true`, making the
# intended fallback abort on kernels without nested schedtune groups.
python3 "$HERE/fix-partition-probe.py" "$ROOT"

# The upstream rootfs writes console-setup's cache in the same second as its
# config (whole-second tar mtimes), so console-setup.sh's `-nt` test sees a
# stale cache and runs `setupcon --save`, which fails on the read-only system
# partition. Mark the cache one second newer than its config: deterministic,
# and exactly the state upstream intended.
cs="$ROOT/etc/console-setup"
if [ -f "$cs/cached_setup_terminal.sh" ]; then
    newest=$(stat -c %Y "$ROOT/etc/default/keyboard" "$ROOT/etc/default/console-setup" | sort -n | tail -1)
    touch -h -d "@$((newest + 1))" "$cs"/cached_*
fi

# Kernel 4.14 needs the installed polkit helper in its supported legacy mode.
bash "$HERE/configure-polkit-legacy.sh" "$ROOT"

# The chroot steps above run without /dev mounted, so their redirections leave a
# plain file named /dev/null in the image.
[ -c "$ROOT/dev/null" ] || rm -f "$ROOT/dev/null"

# DEVEL turns this into a debug build: sshd on, root password set, adb
# unlocked, USB networking up. Kept out of release builds on purpose.
if [ -n "${DEVEL:-}" ]; then
    touch "$ROOT/.writable_image"
    "$HERE/add-devel-access.sh" "$ROOT"
else
    rm -f "$ROOT/.writable_image"
    printf 'variant=release\nssh=off\n' > "$ROOT/etc/a50-image-variant"
fi
