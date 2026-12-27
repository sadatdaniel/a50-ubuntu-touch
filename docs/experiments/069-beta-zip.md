# 069 — Beta zip for TWRP, system-partition layout

26 December 2026. Asked for by the owner: other SM-A505F owners should be able to
install the port from TWRP, like LineageOS. **Not installed on a phone yet, not published.**

## What is in it

| Part | Identity |
|---|---|
| Ubuntu Touch | official `26.04-1.x` daily of 26 December, tarball `d6efabab…` |
| Our packages | `tar`, `waydroid` (`validated-packages.lock`); same upstream base versions as before |
| Android container | GSI 1585 `d08a92e4…` |
| Kernel | `boot-rtc-sync.img` `c8693ff4…` ([068](068-clock-jump-after-sleep.md), sleep test still running) |
| A50 files | overlay, all 43 files and links compared with the finished image |
| `build_number` | 5 |

Against upstream, `Dialogs.qml` differs only by our screenshot fix. Samsung's audio
firmware is not in the kernel image: 121 samples of the 8 firmware files, none found.

Zip: `ubuntu-touch-a50-26.04-1.x-2026-12-26-beta1.zip`, 1295161265 bytes,
`a2ee891203760c8a1d11b6e95c463602ccf6f9b68511e430ef0e1078f95153b3`, in `dl/beta1/` on the
owner's PC only. Built from commit `97dbac3`, steps in [RELEASING](../RELEASING.md).
System image `925cc5c2…`, 3.6 GiB used of 5300 MiB.

## Storage variants

One zip. The installer finds partitions by name and measures them. The A50 is sold with
64 or 128 GB; only 128 GB / 4 GB has run this port. Public device trees
([universal9610-common](https://github.com/eurekadevelopment/android_device_samsung_universal9610-common),
[a505f](https://github.com/Aosp-A505F/android_device_samsung_a505f)) use our boot, recovery
and system sizes. [One TWRP tree](https://github.com/kwshl/twrp_device_samsung_a50dd), with 57 GB
of user data, lists a larger system partition (5976883200 bytes) and vendor. Both layouts are test cases.

## Checked without a phone

`scripts/release/test-installer.sh`, with the shell, `unzip`, `cat` and `sha256sum` of
TWRP and of the UBports recovery (572d), under qemu on loop devices. It found two faults:

- TWRP's `dd` wrote wrong data (`Bad address` on short reads). It may be a qemu effect;
  the installer uses `cat`. The read-back caught it.
- AOSP's `unzip -p` holds a whole entry in memory, so the payload is in 128 MiB parts.

The real zip was installed once this way with TWRP's tools: both partitions match, user
data stayed, `e2fsck` clean.

Not covered: memory use, speed, the real `getprop` value, TWRP's own mounts.

## Phone test (owner present, OK needed)

1. Health check, then recovery. Copy the system partition to
   `/data/a50-ota-test/system-ota4.img` and compare the hashes. **On this phone the old
   September image `/data/ubuntu.img` still exists (seen 27 December), so the installer would
   refuse.** Rename it, do not delete it: `mv /data/ubuntu.img /data/ubuntu.old-layout.img`.
2. Put TWRP back: `flash-recovery-image.sh recovery-twrp.img 8535a9d9… b2c75255… 60893184`.
3. **Update test:** dry run of the installer first, then install the zip in TWRP without
   formatting. Check that apps, files, Wi-Fi and login are still there, then the usual
   list: touch, sound, camera, sleep, Waydroid, failed units.
4. **Clean install test**, separately: back up, Format Data, install, first-start wizard.

**Way back:** in recovery, write `system-ota4.img` to `system` with `cat`, compare, and flash
`boot-rtc-sync.img`. User data is untouched by the update test, not by the clean one.
