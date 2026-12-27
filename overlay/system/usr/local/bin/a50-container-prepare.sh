#!/bin/sh
# Generate the Android-container overrides this port needs, then wire them into
# the container's LXC mount hook.
#
# Runs once per boot, BEFORE lxc-android-config.service starts the container -
# temporary bind sources have to exist by the time mount.sh runs, and it runs
# inside the container's mount namespace where nothing can be fixed afterwards.
#
# Each file below is DERIVED from a vendor or GSI file that is not in git
# (Samsung's blobs are proprietary and the Halium GSI is fetched at build time),
# which is why they are generated here rather than shipped in overlay/.
#
# Idempotent: it only regenerates a file that is missing or older than its
# source, so it costs nothing on a normal boot.
set -eu

BASE=/var/lib/lxc/android
D=/run/a50-android
V=/android/vendor
S=/android/system

log() { echo "a50-container-prepare: $*"; }

[ -d "$BASE" ] || { log "no $BASE - lxc-android-config not installed?"; exit 1; }
mkdir -p "$D"

# --- 1. watchdogd, which freezes every misc device on the system; and swap --
# Samsung's init file sets up zram with sswap, which only exists in One UI. Add
# Android's own way: swapon_all here, a zram0 line in the fstab below (070).
src="$V/etc/init/init.exynos9610.rc"
if [ -r "$src" ] && [ ! -s "$D/init.exynos9610.rc.nowatchdog" -o "$src" -nt "$D/init.exynos9610.rc.nowatchdog" ]; then
    sed -e 's|^\( *\)start watchdogd|\1# start watchdogd  # a50: hangs misc_mtx|' \
        -e 's|^service watchdogd /system/bin/watchdogd|service watchdogd /system/bin/watchdogd_DISABLED|' \
        "$src" > "$D/init.exynos9610.rc.nowatchdog.tmp"
    printf '\non property:sys.boot_completed=1\n    swapon_all /vendor/etc/fstab.exynos9610\n' \
        >> "$D/init.exynos9610.rc.nowatchdog.tmp"
    mv "$D/init.exynos9610.rc.nowatchdog.tmp" "$D/init.exynos9610.rc.nowatchdog"
    log "generated init.exynos9610.rc.nowatchdog"
fi

src="$V/etc/fstab.exynos9610"
if [ -r "$src" ] && [ ! -s "$D/fstab.exynos9610.zram" -o "$src" -nt "$D/fstab.exynos9610.zram" ]; then
    cp "$src" "$D/fstab.exynos9610.zram.tmp"
    printf '\n/dev/block/zram0 none swap defaults zramsize=2952790016,max_comp_streams=8\n' \
        >> "$D/fstab.exynos9610.zram.tmp"
    mv "$D/fstab.exynos9610.zram.tmp" "$D/fstab.exynos9610.zram"
    log "generated fstab.exynos9610.zram"
fi

# --- 2. the GSI's disabled audio HALs --------------------------------------
src="$S/etc/init/init.disabled.rc"
if [ -r "$src" ] && [ ! -s "$D/init.disabled.rc.audiofix" -o "$src" -nt "$D/init.disabled.rc.audiofix" ]; then
    awk '
        /^service vendor\.audio-hal(-2-0)? / { suppress = 1 }
        suppress { print "# a50: audio HIDL re-enabled: " $0 }
        suppress && /^$/ { suppress = 0; print; next }
        !suppress { print }
    ' "$src" > "$D/init.disabled.rc.audiofix.tmp"
    mv "$D/init.disabled.rc.audiofix.tmp" "$D/init.disabled.rc.audiofix"
    log "generated init.disabled.rc.audiofix"
fi

# --- 3. speaker routing -----------------------------------------------------
src="$V/etc/mixer_paths.xml"
if [ -x /usr/local/bin/a50-gen-mixer-paths.py ] && [ -r "$src" ]; then
    if [ ! -s "$D/mixer_paths.a50.xml" ] || [ "$src" -nt "$D/mixer_paths.a50.xml" ]; then
        python3 /usr/local/bin/a50-gen-mixer-paths.py "$src" "$D/mixer_paths.a50.xml" \
            && log "generated mixer_paths.a50.xml" \
            || log "WARNING mixer_paths generation failed - speaker will be silent"
    fi
fi

# --- 4. vendor service manager with the Halium SELinux compatibility library -
# With AppArmor selected, Samsung's service manager aborts in
# selinux_status_open(). Halium already provides these stubs; preload them
# for this service alone, preserving all other vendor service options.
src="$V/etc/init/vndservicemanager.rc"
dst="$D/vndservicemanager.rc.selinux-stubs"
if [ -r "$src" ] && [ ! -s "$dst" -o "$src" -nt "$dst" ]; then
    if [ "$(grep -c '^service vndservicemanager ' "$src")" != 1 ] ||
       grep -q '^[[:space:]]*setenv[[:space:]]*LD_PRELOAD' "$src"; then
        log "unexpected vndservicemanager definition; refusing to replace its environment"
        exit 1
    fi
    sed '/^service vndservicemanager /a\
    setenv LD_PRELOAD libselinux_stubs.so' "$src" > "$dst.tmp"
    mv "$dst.tmp" "$dst"
    log "generated vndservicemanager.rc.selinux-stubs"
fi

# --- 5. add a native LXC mount hook after the upstream one -------------------
# /run is noexec in Halium. Keep executable hooks in the packaged image;
# only their configuration is generated in /run. Preserve the current
# upstream config and append LXC's supported second mount hook.
if mountpoint -q "$BASE/config"; then
    [ "$BASE/config" -ef "$D/config" ] || {
        log "config has an unexpected overlay; refusing to stack another"
        exit 1
    }
else
    cp -a "$BASE/config" "$D/config"
    if ! grep -q 'a50-mount-hooks.sh' "$D/config"; then
        printf '\nlxc.hook.mount = /bin/sh /var/lib/lxc/android/a50-mount-hooks.sh\n' >> "$D/config"
    fi
    mount --bind "$D/config" "$BASE/config"
    log "runtime LXC configuration overlay installed"
fi
