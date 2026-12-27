#!/bin/bash
# Rebuild overlay/partitions/dtb.img from the kernel source and compare it with the committed file.
#
#   docker run --rm -v "$PWD:/repo:ro" -v "$PWD/out:/o" ubuntu:22.04 /repo/scripts/release/build-dtb.sh /o/dtb.img
#
# Only the .dts and the host's dtc matter, so any arm64 GCC will do. Needs root (apt) and network.
set -euo pipefail
OUT=$(realpath -m "${1:?usage: $0 OUT.IMG}")
COMMITTED=$(cd "$(dirname "$0")/../.." && pwd)/overlay/partitions/dtb.img
KERNEL=https://codeload.github.com/sadatdaniel/android_kernel_samsung_exynos9610_mint/tar.gz/c0f34d8e12914f40c022711850b6a7d3abc1252b
MKDTBOIMG="https://android.googlesource.com/platform/system/libufdt/+/9b70f594cf149c7c73989c78f03d210f8aa1c1f6/utils/src/mkdtboimg.py?format=TEXT"
MKDTBOIMG_SHA=04011264802cc566cb994b71344fd20e6f58363293e4ce80757b8176a165d7be

export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq --no-install-recommends ca-certificates curl bc bison flex gcc make perl \
    libc6-dev libssl-dev python3 gcc-aarch64-linux-gnu > /dev/null
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
mkdir "$W/src" "$W/obj"
curl -fsSL "$KERNEL" | tar -xz --strip-components=1 -C "$W/src"
curl -fsSL "$MKDTBOIMG" | base64 -d > "$W/mkdtboimg.py"
echo "$MKDTBOIMG_SHA  $W/mkdtboimg.py" | sha256sum -c -

# CROSS_COMPILE_ARM32 only has to be set: the 32-bit vDSO is not built here.
m() { make -s -C "$W/src" O="$W/obj" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- \
    CROSS_COMPILE_ARM32=aarch64-linux-gnu- HOSTCFLAGS='-fcommon -O2' "$@"; }
m halium_a50_defconfig
m exynos/exynos9610.dtb
python3 "$W/mkdtboimg.py" cfg_create "$OUT" "$W/src/arch/arm64/boot/dts/exynos/dtb_exynos.cfg" \
    --dtb-dir "$W/obj/arch/arm64/boot/dts/exynos"
# Zeros up to the 8 MiB partition, so nothing of a previous (signed) image stays behind it.
truncate -s 8M "$OUT"
sha256sum "$OUT"
cmp "$OUT" "$COMMITTED" && echo "PASS: identical to the committed dtb.img"
