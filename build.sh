#!/bin/bash
set -xe

# The standard UBports community-port wrapper, with the build tools pinned:
# the upstream branch moves, and an unpinned clone makes two builds of the same
# commit differ. Move the pin deliberately, with a rebuild and boot test.
TOOLS_COMMIT=7dd99e0de224931a7af1ffcc8d41f3c4c51f5316
if [ ! -d build ]; then
    git clone https://gitlab.com/ubports/porting/community-ports/halium-generic-adaptation-build-tools build
    git -C build checkout --detach "$TOOLS_COMMIT"
fi
[ "$(git -C build rev-parse HEAD)" = "$TOOLS_COMMIT" ] || { echo "E: build/ is not at $TOOLS_COMMIT" >&2; exit 1; }
# Google's prebuilt clang 11, 12 and 14 all build a kernel that hangs before its
# first printk on this device (docs/SESSION-HANDOFF-22.md). Use the compiler the
# kernel's own maintainers publish for it instead, at the commit of the
# boot-tested build. The tools skip their download when linux-x86/ exists.
CLANG_COMMIT=32074ae4fc8e2269569fdff26a22da037388c3e3
if [ "$(. ./deviceinfo && echo "$deviceinfo_kernel_clang_revision")" = proton-13 ]; then
    CLANG_DIR=workdir/downloads/linux-x86/clang-proton-13
    if [ ! -x "$CLANG_DIR/bin/clang" ]; then
        rm -rf workdir/downloads/linux-x86
        git init -q "$CLANG_DIR"
        git -C "$CLANG_DIR" fetch -q --depth 1 https://gitlab.com/TenSeventy7/exynos9610_toolchains_fresh.git "$CLANG_COMMIT"
        git -C "$CLANG_DIR" checkout -q --detach FETCH_HEAD
    fi
    [ "$(git -C "$CLANG_DIR" rev-parse HEAD)" = "$CLANG_COMMIT" ] || { echo "E: clang is not at $CLANG_COMMIT" >&2; exit 1; }
    # Not deviceinfo_kernel_llvm_compile: that links the host tools against
    # compiler-rt, which this package lacks. Same approach as the OnePlus 9 port.
    export LLVM=1 LLVM_IAS=1
fi
# The Samsung kernel Makefile turns PLATFORM_VERSION into -DANDROID_VERSION /
# -DANDROID_MAJOR_VERSION (used by Wi-Fi, camera ISP and sdcardfs code). The
# boot-tested build compiles with 120000 / 's', i.e. 12.0.0; without it the
# tools build gets the 990000 fallback (compile-command diff, 2026-10-20).
export PLATFORM_VERSION="${PLATFORM_VERSION:-12.0.0}"
./build/build.sh "$@"
