# A50 container mount hook. LXC runs it with /bin/sh after the upstream
# mount hook, in the container mount namespace before Android init starts.
#
# Everything here overrides a file the Halium GSI or Samsung's vendor image
# ships.  The host cannot do it: /vendor and /system are mounted separately in
# the container's namespace, so a bind mount made on the host is invisible in
# there.  That is why these are hooks and not overlay files.
#
# Generated sources live in /run/a50-android; packaged empty RC files stay in
# /var/lib/lxc/android. /usr/local/bin/a50-container-prepare.sh
# runs before lxc-android-config.service.  Each bind is guarded, so a missing
# source degrades to "unfixed" rather than to a container that will not start.

A50_HOOKS=/run/a50-android
A50_STATIC=/var/lib/lxc/android

# Samsung's vendor service manager uses SELinux even when the host selects
# AppArmor. Use Halium's existing compatibility library for this service.
if [ -f "$A50_HOOKS/vndservicemanager.rc.selinux-stubs" ]; then
    mount --bind "$A50_HOOKS/vndservicemanager.rc.selinux-stubs" \
        "${LXC_ROOTFS_MOUNT}/vendor/etc/init/vndservicemanager.rc"
fi

# Samsung's watchdogd opens /dev/watchdog (misc minor 130); that open spins
# forever in kernel while holding the global misc_mtx, which freezes EVERY
# misc-device open system-wide - mali0, ion, binder, hwbinder, uinput.  Proof:
# "MISCDBG: pid=N comm=watchdogd GOTLOCK minor=130" with no matching release.
# docs/experiments/006-what-we-missed.md
if [ -f "$A50_HOOKS/init.exynos9610.rc.nowatchdog" ]; then
    mount --bind "$A50_HOOKS/init.exynos9610.rc.nowatchdog" \
        "${LXC_ROOTFS_MOUNT}/vendor/etc/init/init.exynos9610.rc"
fi

# The vendor's fstab plus a zram0 line, for the swapon_all in the file above.
if [ -f "$A50_HOOKS/fstab.exynos9610.zram" ]; then
    mount --bind "$A50_HOOKS/fstab.exynos9610.zram" \
        "${LXC_ROOTFS_MOUNT}/vendor/etc/fstab.exynos9610"
fi

# f_conn_gadget.c calls misc_register() on a STATIC miscdevice with no
# already-registered guard.  usb_moded (host) and vendor_init (container) both
# drive USB gadget configfs, so the function is instantiated twice;
# INIT_LIST_HEAD then points that node at itself while its old neighbours still
# point to it, making misc_list circular - and the next list_for_each_entry in
# misc_open() spins forever holding misc_mtx.  Ubuntu Touch's usb_moded owns
# USB here, so the Android side simply must not create the gadget.
# docs/experiments/006-what-we-missed.md
if [ -f "$A50_STATIC/usb.rc.empty" ]; then
    mount --bind "$A50_STATIC/usb.rc.empty" \
        "${LXC_ROOTFS_MOUNT}/vendor/etc/init/init.exynos9610.usb.rc"
fi

# Two Samsung vendor daemons wedge the container: emservice spins inside a
# vendor module holding misc_mtx, and cass blocks forever opening umts_boot0
# before the CP has booted.  Neither has any role in Ubuntu Touch.
if [ -f "$A50_STATIC/rc.empty" ]; then
    mount --bind "$A50_STATIC/rc.empty" \
        "${LXC_ROOTFS_MOUNT}/vendor/etc/init/emservice.rc"
    mount --bind "$A50_STATIC/rc.empty" \
        "${LXC_ROOTFS_MOUNT}/vendor/etc/init/cass.rc"
    # Samsung's Knox daemons vaultkeeperd and proca. The UBports Galaxy Z Fold3
    # port replaces the same two files. docs/experiments/070-install-from-stock.md
    mount --bind "$A50_STATIC/rc.empty" \
        "${LXC_ROOTFS_MOUNT}/vendor/etc/init/vaultkeeper_common.rc"
    mount --bind "$A50_STATIC/rc.empty" \
        "${LXC_ROOTFS_MOUNT}/vendor/etc/init/pa_daemon_teegris.rc"
fi

# The Halium GSI's init.disabled.rc points BOTH vendor.audio-hal and
# vendor.audio-hal-2-0 at binaries that do not exist (_DISABLED /
# _HYBRIS_DISABLED suffixes), so no Android audio HAL runs at all.
# docs/experiments/007-abox-firmware-too-early.md
if [ -f "$A50_HOOKS/init.disabled.rc.audiofix" ]; then
    mount --bind "$A50_HOOKS/init.disabled.rc.audiofix" \
        "${LXC_ROOTFS_MOUNT}/system/etc/init/init.disabled.rc"
fi

# The real Samsung HAL (audio.primary.exynos9610.so) is 32-bit only and exists
# only in /vendor/lib/hw, so a 64-bit audio stack cannot load it and silently
# falls back to the generic stub - which hands back a stream with a NULL op
# table and discards every write.  Android's own 64-bit audio.hidl_compat
# wrapper forwards the legacy calls to the real 32-bit HIDL service over
# /dev/hwbinder; present it at the name a 64-bit loader resolves.
if [ -f /android/system/lib64/hw/audio.hidl_compat.default.so ]; then
    mount --bind /android/system/lib64/hw/audio.hidl_compat.default.so \
        "${LXC_ROOTFS_MOUNT}/vendor/lib64/hw/audio.primary.default.so"
fi

# The stock mixer_paths.xml routes the speaker amplifier from SIFS1, which is
# fed by RDMA7 - a channel this ABOX DSP firmware NACKs - so nothing ever
# reaches the amp.  The generated copy points UAIF2 at SIFS0 and drops the
# codec from the speaker-only paths.
# docs/experiments/007-abox-firmware-too-early.md
if [ -f "$A50_HOOKS/mixer_paths.a50.xml" ]; then
    mount --bind "$A50_HOOKS/mixer_paths.a50.xml" \
        "${LXC_ROOTFS_MOUNT}/vendor/etc/mixer_paths.xml"
fi
