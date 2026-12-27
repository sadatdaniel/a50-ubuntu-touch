# 069 — Beta zip for TWRP, system-partition layout

26 December 2026. Asked for by the owner: other SM-A505F owners should be able to
install the port from TWRP, like LineageOS. **Beta 1 failed on the phone, beta 2 runs; neither is published.**

## Beta 1 on the phone, 27 December: installs, but Lomiri does not start

- TWRP 3.7.1: dry run passed (37 s), install took 102 s, both partitions matched the zip in a
  separate read, user data stayed, first start 43 s, no failed system units.
- **Lomiri exits with 127**, `undefined symbol: qtmir::BasicSetDisplayConfigurationStorage`; the
  phone falls back to a login screen that cannot log in.
- Cause is upstream: the daily of 26 December has `qtmir` of 23 December
  ([qtmir!199](https://gitlab.com/ubports/development/core/qtmir/-/merge_requests/199), Mir 1 removed)
  but `lomiri` of 21 December. Fixed in [lomiri!391](https://gitlab.com/ubports/development/core/lomiri/-/merge_requests/391),
  merged 27 December; the two `lomiri` main builds after it failed, so no fixed daily exists yet.
- Our tests never loaded Lomiri. `finalize-rootfs.sh` now runs `ldd -r` on it and refuses such a
  rootfs. Checked: it refuses the faulty system and accepts beta 2.

**Beta 2:** same parts on the official daily of 23 December (`f9c29f23…`, tarball `fce0b2f3…`, from
release `inputs-20261223`), which this phone ran as OTA 4. `build_number` 6, built from `0d82baf`.
`ubuntu-touch-a50-26.04-1.x-2026-12-27-beta2.zip`, 1298965180 bytes,
`179a097b3a45b3f19473d233cb7c0a5c31d100a68ecbda1620705692d56c2fe5`; system image `a6e53c40…`.
`e2fsck` and `dpkg --audit` clean.

**Installed 27 December about 13:00** over beta 1 with TWRP, without formatting: dry run passed,
100 s, both partitions read back equal. Lomiri runs, no failed system or user units, no service
crash in the first minute, Wi-Fi, 12 apps, photos and videos still there. After 33 minutes: no service
crash, no failed unit, no kernel error, RTC 0.01 s from the system clock.

**Owner's test, log read at 15:01 (1 h 56 min up):** the owner reports that all works. In the log:

| Test | Result |
|---|---|
| Stability | no service crash, no failed unit, no kernel error; no new journal file since 13:38, so the clock was not set back in 43 sleeps |
| Photo | pass, saved as a complete 1.8 MB JPEG |
| Video | pass at 17:06: 10.4 s, 2336x1080, plays in Gallery. Sound is dull, see below |
| Waydroid | pass, Android ready 31 s after opening, still running half an hour later |
| Sleep | pass, 43 sleeps, about 24 min asleep, also with Waydroid running; 4 attempts refused (`EBUSY`), each harmless |
| Alarm from sleep | pass: Timer app set for 14:59:48, phone woke at 14:59:48.1 after 2 min 15 s asleep and played the sound. No calendar event was added on this build |

**Sound in videos (known issue, upstream).** Measured: 10.41 s of sound for 10.37 s of picture, no dropouts, peak
-13 dBFS, microphone path 48181 samples/s for a nominal 48000, so speed is right. Nothing above
9.6 kHz: `qtubuntu-camera` records AAC at a fixed 48 kbit/s
([source](https://gitlab.com/ubports/development/core/hybris-support/qtubuntu-camera/-/blob/main/src/aalmediarecordercontrol.cpp),
marked FIXME), from a mono microphone stream. That is upstream code for all devices, not an A50 file.
The video of 23 December has the same limit. The owner
reports that the Recorder app sounds fine, and its file reaches 20 kHz with a normal voice pitch
(129 Hz), so the microphone and its driver are good.

Same words by the same person in both apps, 17:17:

| | Camera | Recorder |
|---|---|---|
| Median pitch | 150 Hz | 154 Hz |
| Ten counted words, holes in speech | 10, none | 10, none |
| Speech level | -23 dBFS | -27 dBFS |
| Background in pauses | -55 dBFS | -65 dBFS |
| Upper limit | 9.6 kHz | about 20 kHz |

So the camera records the voice correctly: no speed, pitch or dropout fault (the 420 Hz of the first
video was another sound). What remains is the low upstream bitrate and more background noise, about 6 dB
after allowing for level; one pair of recordings does not show whether that is the room or the camera.
Known issue, not a blocker for the zip. The fix belongs in `qtubuntu-camera`.

Load average of 16 is not work: 16 kernel threads (13 of them `tz_worker` and `simpleinteractive`)
wait in state D, the CPU is 93 % idle.

The clean-install test is open.

Way back: `/data/a50-ota-test/system-ota4.img` `9ce88344d550cd4b4bd9f411a945fa8def3bab90152556a08d2b189a2b5bd2db`,
kernel unchanged. TWRP is on the recovery partition; the UBports recovery is `b2c75255…`.

## What was in beta 1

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
