# 070 — Installing from Samsung's firmware or another ROM

27 December 2026. Question from the owner: how do other people get from stock Android, or from
another ROM, to this port? **Answer so far: not proven. Every test ran on one phone whose
`vendor`, `dtb` and `vbmeta` partitions were not Samsung's originals.** Nothing was changed on the phone.

## How the test phone differs from a stock phone

In August it ran a LineageOS 22.1 GSI on Samsung's vendor `A505FDDS9CWA2`, with TWRP, multidisabler 3.1
and the MintBeta-1413 AOSP kernel zip. Our installer never writes these partitions, so the changes stayed.

| Partition | On the test phone | Stock | Checked by |
|---|---|---|---|
| `vbmeta` | flags 3, checks off (a patched file lies next to TWRP in the owner's Odin folder) | checks on | saved image of August |
| `dtb` | Mint's, 134329 bytes identical to the file in its zip (its script runs `flash_generic dtb`) | Samsung's | image read on 27 August; no later write known |
| `vendor` | `vaultkeeper` and `proca` services commented out, `proca` and `wsm` removed from the manifest, `fileencryption=ice` replaced, a zram fstab added | all present | file dates, and a comparison with the owner's stock CWA2 `vendor.img` |

So [068](068-clock-jump-after-sleep.md) and the README were wrong to call `dtb` and `vendor` Samsung's originals.

What each means for a stock phone:

- **Encryption entry: no problem expected.** Halium's `mount_all` patch
  ([0002](https://github.com/Halium/hybris-patches/blob/halium-11.0/system/core/0002-halium-init-modify-mount_all-to-skip-mounts-and-trig.patch))
  skips the mounts and always reports "not encrypted". `/data` still has to be formatted.
- **zram fstab: a stock phone has no swap, see the phone test below.** Ubuntu Touch's `zram-touch` only
  switches on a zram that the container has already sized.
- **`vaultkeeper`, `proca`: unknown,** so beta 3 stops them. `cass` and `emservice`, two services of the same kind, did hang the container.
- **`dtb`: unknown,** so beta 3 brings its own. Our Mint-based kernel has never started with Samsung's DTB.
- **`dtbo`: no change needed.** The test phone has Samsung's signed one (`A505FDDS9CVJ1`).

## What the conventions say

- **LineageOS wiki** ([Galaxy S10](https://wiki.lineageos.org/devices/beyond1lte/install/)): install the required stock
  version first, also when coming from another custom ROM; unlock; recovery from Download mode; format data; install.
  Some Samsung guides also flash a `vbmeta.img` ([A52](https://wiki.lineageos.org/devices/a52q/install/)).
- **TWRP** ([A505F](https://twrp.me/samsung/samsunggalaxya505f.html)): without a vbmeta image with verity disabled,
  TWRP leaves the phone unable to start. Use the `.tar` with Odin.
- **UBports Samsung ports** replace vendor files with bind mounts from `halium-overlay/vendor/`. The Galaxy Z Fold3 port
  has `cass.rc` and `vaultkeeperd` there; the S10 port asks for a given vendor image.
- XDA refuses automated reading, so the A50 threads are unread.

**TWRP:** the tested build `twrp-3.7.1_12-0-a50.img.tar`
(`d4e9abd7bf7a0e9a4ccaeee66f21d3cef311490a56ef33347adf9d21cf9f1869`) is no longer on twrp.me; the
official page now offers `twrp-3.7.0_11-0-a505f`, not tested with our zip.

## Route for the guide

One route for everybody, because it gives a known start: Samsung's Android 11 with Odin, unlock, TWRP with
vbmeta, Format Data, our zip. Other ROMs may replace `vendor`, `dtb` or `dtbo`; stock puts them back.

## Changed in beta 3

| What | How | Convention |
|---|---|---|
| `dtb` | `overlay/partitions/dtb.img`, in the zip and the device tarball | the build tools copy `overlay/*` next to `partitions/`; `system-image-upgrader` writes `partitions/NAME.img` to every partition in the recovery's fstab, so `recovery.fstab` now lists `dtb`. The S20 and A33 ports also commit a prebuilt DTB, but theirs goes into the boot image. No official port with a separate `dtb` partition was found |
| `vaultkeeper`, `proca` | `vaultkeeper_common.rc` and `pa_daemon_teegris.rc` replaced by an empty file inside the container | the Galaxy Z Fold3 port does it with `vaultkeeper_common.rc` and `pa_daemon_qsee.rc`, the Qualcomm twin |
| Other ROMs' `vendor` | the installer wants Samsung's build number (`A505F…`), not its fingerprint, which other ROMs copy | as the LineageOS guides: stock first |

**The DTB is not a new risk:** built from our kernel source (`scripts/release/build-dtb.sh`) it is byte-identical to
Mint's (`5c25a978…`), and padded with zeros to 8 MiB identical to the test phone's partition in August (`13d08eac…`).

Checked off the phone: DTB rebuilt in a clean container, installer tests with the tools of TWRP 3.7.1 and of the UBports
recovery (now also: refuses another ROM's vendor, writes and reads back `dtb`), packaging test.
Not checked: an OTA that writes `dtb` (needs a recovery built with the new fstab), `wsm` (stays in the vendor manifest;
it only starts when an app asks for it).

**Built 27 December, not published:** `ubuntu-touch-a50-26.04-1.x-2026-12-27-beta3.zip`,
1298936349 bytes, `906a05c114b7df2b3aefaf5ba29f0a5d034d43aba4d47ea44627a68bf3ebca73`; system image `4031e1d2…`,
`build_number` 7, from `b567078`. Same Ubuntu inputs and kernel as beta 2 ([069](069-beta-zip.md)). `dpkg --audit` and
`ldd -r` on Lomiri clean; the whole zip installed with TWRP's own tools on test partitions, all three images read back
equal, `e2fsck` clean. CI run 52163534771 puts `dtb.img` in the device tarball too.

## Beta 3 on the phone, 27 December, owner present

| Step | Result |
|---|---|
| Install over beta 2 with TWRP, no formatting | pass; `system`, `dtb`, `boot` read back equal; `dtb` was already the same file |
| Start with the old `vendor` | pass, back after 29 s, no failed unit; the owner reports that all works |
| Samsung's original CWA2 `vendor` written (`0916aeff…`, unpacked from the owner's stock image) | read back equal |
| Start with it | pass, back after 31 s, no failed unit, no service or kernel crash in the first 5 minutes, Wi-Fi and sound outputs present, `vaultkeeper` and `proca` not running |
| Swap | **missing**, about 2.2 GB of memory free without load |

**Cause of the missing swap:** the test phone's zram came from Mint's `vendor` files (`fstab.zram`, 2.75 GiB, and
`swapon_all` in `init.exynos9610.rc`). Samsung's own file starts `/system/bin/sswap`, which only exists in Samsung's
Android. The Galaxy Z Fold3 port ships an fstab with a `zram0` line for the same purpose. Beta 4 needs that.

`lomiri-indicator-datetime` crashed once at the first of these starts and came back by itself; the same happened once in
an earlier start, so it is not related to `vendor`.

The phone now has beta 3 and Samsung's `vendor`. Way back: `before-beta3/{vendor,dtb,boot}.img` in the phone's
`a50-next` folder (`vendor` `48f5e9bf…`, also on the owner's PC), then beta 2. On 28 December the owner was asked to try
sound, photo, video and Waydroid with this `vendor` and reports that all works. Not covered by it: Samsung's `dtbo`/`vbmeta` state after Odin, a fresh `/data`.

## Beta 4: swap without Mint's `vendor`

- Android 11's own way (`fs_mgr_swapon_all` in AOSP): a `zram0` line in the fstab and `swapon_all` in an init file.
  The Fold3 port ships such an fstab. `a50-container-prepare.sh` adds both to copies of Samsung's
  `fstab.exynos9610` and `init.exynos9610.rc`, which the mount hook puts over the originals. Same size as before
  (2952790016 bytes) and same trigger (`sys.boot_completed`). Mint's 512 MiB file for moving idle pages to flash is left
  out: only Android's system server uses it, and Ubuntu Touch does not run that.
- Ubuntu Touch's `zram-touch.service` cannot do it: it requires `android-lxc-config.service`, but the unit is called
  `lxc-android-config.service`, so it never starts. Upstream typo, draft 14 in [upstream-drafts](../upstream-drafts.md).
- Checked off the phone: the script and the mount hook run on Samsung's real CWA2 files; only the intended lines differ.
- **Built 27 December, not published:** `ubuntu-touch-a50-26.04-1.x-2026-12-27-beta4.zip`,
  1298901235 bytes, `c3b4fdaadc10f8f8900eae4a1a76035f9f053f3cc4a8c2514b120f6ad1d2c3b1`; system image `c6e994b9…`,
  `build_number` 8, from `de9b3d4`, otherwise the same inputs as beta 3. `dpkg --audit` and `ldd -r` on Lomiri clean; full
  install with TWRP's own tools on test partitions passed.

**On the phone, 28 December, owner present:** dry run passed; installed over beta 3 with TWRP, no formatting, `vendor`
left alone; `system`, `dtb`, `boot` read back equal and `vendor` unchanged. Back after 30 s, no failed unit, no crash.
**Swap works:** `/dev/block/zram0`, 2883580 KiB, lz4, on with Samsung's original `vendor`. Two minutes after
the start, with Waydroid and the YouTube app open, 573 MiB were in it, held in 168 MB of memory; 1.3 GB still available, no
service crash, no out-of-memory kill. Long use on beta 4 is not tested yet. Way back: `beta3.zip` in the phone's `a50-next` folder.

**Open: Waydroid stayed on the loading screen once**, opened 67 s after the first start of beta 4. Android itself was
running (ready after 31 s, launcher up, network fine, no memory pressure), and its display service had connected to
Lomiri (`SessionAuthorizer::connection_is_allowed`), but no window followed. In the good starts Lomiri logs
`Surface::set_keymap` right after that line (0.04 to 0.2 s); here it never came, so Lomiri kept showing its splash.
`waydroid session stop` and opening it again worked, with the same swap and the YouTube web app still open. The other two starts
in the journal (27 December 14:31, 28 December 10:14) were good. Cause unknown; it looks like a timing problem between
Waydroid's display service and Lomiri. Not shown to come from beta 4: its only change is the swap, but one start each
proves nothing. After the next restart Waydroid was opened 80 s after the start and its window came up normally, so opening it early
does not always fail. No matching upstream report found. If it returns: note the time since boot and look for the two log lines.

## Beta 5: Restart and Power off

- **Problem:** Restart or Power off with apps open crashes Lomiri; only the shell comes back. General Ubuntu Touch bug, see
  [the handoff](../SESSION-HANDOFF-23.md). Known workaround: close all apps first.
- **Fix:** UBports' own, [lomiri!387](https://gitlab.com/ubports/development/core/lomiri/-/merge_requests/387) at `882b622e`,
  still open upstream (its latest pipeline failed, reason not readable without a login). Applied unchanged to our exact Lomiri
  version (`bc4949e`) by `scripts/experiments/build-lomiri-restart-package.sh`, built against the library versions of our rootfs,
  [run 52291280173](https://github.com/sadatdaniel/a50-ubuntu-touch/actions/runs/52291280173). **Drop it when the official rootfs has it.**
- UBports' tests for the two changed parts pass (9 and 5, incl. `closeAllWindowsWhileAppsAreStarting`); the full suite was not run.
  Against the official packages: same files, modes, dependencies and QML; programs rebuilt, PNGs compressed differently with equal pixels.
- **Built 28 December, not published:** `ubuntu-touch-a50-26.04-1.x-2026-12-28-beta5.zip`, 1309105223
  bytes, `4674e55189144b1245d937d88bd5a28fb8a04c0a61e663dc0924aa5d3edbe13a`; system image `0a8bbd09…`, `build_number` 9,
  from `08e99fd`. Package list differs from beta 4 only in the four Lomiri packages. `dpkg --audit` and `ldd -r` clean; full install with
  TWRP's own tools on test partitions passed.
- **Others can rebuild it:** with the owner's OK the four packages and an updated `SHA256SUMS` were added to release `inputs-20261223`
  on 28 December; downloaded again, all four match the lock. The whole `fetch-release-inputs.sh` was not run again.
- **Installed on 28 December, owner present:** dry run and TWRP install passed (99 s); system, dtb and boot read back equal, vendor
  unchanged; back after 29 s, 0 failed units, swap on. Way back: `a50-next/beta4.zip` on the phone.
- **First button test, 28 December: Restart and Power off both worked, but no app was open**, so this proved nothing about the fix. The log shows
  11 s and 1 s between unlocking and the power key, only the four system connections to Lomiri
  (`connection_is_allowed`; an open app adds one) and no `lomiri-app-launch--application-…` service being stopped. Beta 4 also restarted
  correctly that day with only Waydroid open, so the test needs **several** apps.
- **Second button test, 28 December, PASS:** with Settings, Gallery, Browser and Waydroid open (all four started in the log and
  connected to Lomiri), Restart gave "The system will reboot now" 17:08:08 and Power off "The system will power off now" 17:09:45, both
  through to `shutdown.target`; no SIGSEGV of Lomiri. On beta 2 the same tap ended in that crash (27 December, 22:14:17). One pass each.
- Seen while closing, on beta 4 too: `nuntium` (MMS service) crashes, and Lomiri can end with ABRT after "The system will reboot now". Harmless there.
- The short start 14 s after Power off with the cable in fits UT's charging mode (`charger.target`); the next start had reset reason 7.

- Still open: `lomiri-indicator-datetime` crashes at the start of some boots (3 of the last 11) and is restarted by itself.

## Our own vbmeta image, 28 December

- **Convention:** LineageOS offers a `vbmeta.img` of its own build for its Qualcomm Samsungs
  ([template](https://github.com/LineageOS/lineage_wiki/blob/main/_includes/templates/device_specific/before_recovery_install_samsung_qcom.md)).
  Read from its S20 FE and A52 files: SHA256_RSA4096, flags 3. The A50 device trees of
  [Eureka](https://github.com/eurekadevelopment/android_device_samsung_universal9610-common/blob/HEAD/BoardConfigCommon.mk) and
  [raaydown](https://github.com/raaydown/android_device_samsung_a50) set `--flags 3` too. LineageOS has no official A50 build;
  the one on the owner's PC is a generic system image without any A50 part.
- **Ours:** `scripts/release/build-vbmeta.sh`, AOSP's `avbtool` 1.3.0 and public test key, both pinned by hash. `vbmeta.img`,
  4096 bytes, `98960d1dd261dd41ef6be611dc3afa357fe08b5e475ce58f7f5329a264b25025`, the same from Ubuntu 22.04 and 24.04;
  `verify_image` passes. `vbmeta.tar` for Odin differs between tar versions, its content does not.
- **Differences to the LineageOS files and to the one on the test phone** (Samsung's, patched to flags 3): no descriptors and rollback
  index 0 (the test phone's is 0 too). With flags 3 descriptors should not be read.
- **On the phone, 28 December, owner present, PASS:** old image (`049f6b0c…`, the same as in August) saved, ours written in TWRP and read back;
  TWRP 3.7.1 started again after 36 s and Ubuntu Touch after 30 s, no failed unit, swap and Wi-Fi on. It stays on the phone. Way back:
  `a50-next/before-vbmeta/vbmeta.img` on the phone. Written with TWRP, not with `samloader` or Odin, and only the first
  4096 of 65536 bytes are ours, as those tools would do too.
- **Tool for the guide:** `samloader-rs`, which the LineageOS wiki now uses for Samsung phones, also for Exynos ones
  ([A53](https://wiki.lineageos.org/devices/a53x/install/)). It downloads Samsung's firmware and flashes it. Not run by us yet.
- README rewritten in the format of the official ports (Galaxy S10, Moto G52, OnePlus 9, Lenovo M10). Its install steps are what
  the test below must follow word for word.

## TWRP 3.7.0, the build people can still download, 28 December

`twrp-3.7.0_11-0-a505f.img` from twrp.me, 47757312 bytes, `352bb21e…`, equal to the checksum published there. With its own tools, off the phone:
all 14 installer checks pass, and beta 5 installs completely on test partitions. It has not been started on the phone.

## Clean install of beta 5, 28 December, owner present

The owner followed the README: Wipe, Format Data, Reboot Recovery, `adb push`, Install, Reboot System. `/data` was new ext4; `vendor`
(`0916aeff…`), `dtb` and our `vbmeta` as before. Setup wizard finished, no crash, no failed unit, swap on, own machine ID.

**Wi-Fi: FAIL.** The network menu saved the owner's network with `connection.interface-name=p2p0`, the Wi-Fi Direct device, and
NetworkManager reported `ssid-not-found` again and again. NetworkManager manages `p2p0`, `swlan0` and `wlan0` alike, and the menu shows
all three. The old installation happened to be saved for `swlan0`, so this stayed hidden: only a clean install shows it.

- **Convention:** the Galaxy Z Fold3 and S7 ports ship `90-swlan0-p2p0-unmanaged.conf`, so only `wlan0` is left. Taken over with one
  difference: as a `[device]` section with `managed=0`, which NetworkManager's manual calls the better choice, because
  `keyfile.unmanaged-devices` would replace Ubuntu's own list. NetworkManager 1.54.3 on Ubuntu 26.04 reads both as intended.
- **Needed with it:** `a50-wifi-power.py` prepared the driver for sleep through `swlan0` and does nothing when that is off. It now uses
  `wlan0`; the driver applies the command to all its devices (`slsi_set_host_suspend_mode`).
- **Cost:** hotspot and Wi-Fi client can no longer run at the same time ([016](016-hotspot-netplan.md)), as on the S7 port.
- **Tried on the phone the same day, PASS:** the owner hid both devices with `nmcli device set … managed no` (until the next restart), forgot the
  network and added it again: saved for `wlan0`, connected, internet reachable. The file itself is not on the phone yet. A network saved for `p2p0` or `swlan0` has to be forgotten and added again. To check: Wi-Fi after a clean
  install, hotspot, sleep.

**Waydroid: PASS.** `sudo waydroid init` in the Terminal (about 17 min on this network), then Android starts; its images take 2.0 GB on
`/data`, more than the 1.3 GB free on `system`, so they cannot be shipped in the image. Sound and camera: owner's answer pending.

### Seen on the clean install the same evening, open

- **Touch stuck once, 18:32:51 (explained [below](#touch-freeze-found-and-explained-29-december)).** The keyboard was up and took key presses, nothing else reacted to touch. Lomiri was the same process, idle,
  with no crash; the touchscreen sent normal events. The only hint: `MirSurfaceItem(maliit-server) - Got a QEvent::TouchBegin while
  there's still an active/unfinished touch sequence`, 14 s after unlocking. It ended at about 18:35:40: `maliit-server` was restarted over
  adb and the owner pulled down the panel; which of the two helped is unknown. No matching upstream report found. If it returns: pull down
  the panel first, and look for that line.
- **The network menu shows only the connected network.** While connected, NetworkManager does not search periodically
  (`_scan_notify_allowed` in 1.54.3) and the menu never asks for it; the hidden devices used to do the searching. Expected on every
  phone with one Wi-Fi device, not checked on another one. Turning Wi-Fi off and on should bring the list back (owner to confirm).
- **`avahi-daemon` fails** (`socket() failed: Permission denied`), started 18:27:44 by a change in Settings. The kernel has
  `CONFIG_ANDROID_PARANOID_NETWORK=y` and `avahi` is not in `android_net`; Ubuntu Touch adds `systemd-resolve` and
  `systemd-timesync` to it. Affects finding the phone by name on the local network only.
- **Large gap in the opened panel.** Items are at least 210 px wide (`units.gu(10)`); our `DisplayCutoutsExpanded` leaves 400 px beside the
  notch, so only one fits. The guide's sample (same width and grid unit) has `460 0 160 147`, which leaves 420 px, two items. The note
  in [display-cutout.md](../display-cutout.md) that this is an upstream limit is wrong for this gap. **Fixed:** tried live on the phone with the guide's value, the owner confirms the spacing; in the overlay for beta 6.

## Beta 6: Wi-Fi and the opened panel

**Built 28 December, on the phone since the same evening, not published:** `ubuntu-touch-a50-26.04-1.x-2026-12-28-beta6.zip`, 1309233473 bytes,
`2793aab8c3dd49aa789ff00d4cdfabdbd8b0c1c3b67316fa5734d61c55340e1f`; system image `493aa404…`, `build_number` 10, from `cd6105f`.
Same 1657 packages, kernel and `dtb` as beta 5. New: only `wlan0` for NetworkManager, the sleep helper on `wlan0`, notch width of the
opened panel. File system and `dpkg --audit` clean, `ldd -r` on Lomiri clean, our files as committed,
full install with TWRP 3.7.1's tools on test partitions passed.

**Installed over beta 5 without erasing, 28 December 20:35, owner present:** dry run passed, install 102 s, `system`, `boot` and `dtb` read back equal,
`vendor` and `vbmeta` unchanged. Back after 23 s: `build_number` 10, no crash, swap on, `wlan0` connected, `p2p0` and `swlan0`
unmanaged from the start. Failed: only `avahi-daemon` (service and socket), as before. Way back: the beta 5 zip on the owner's PC.
Open, owner: forget the Wi-Fi network and add it again, panel, sleep, hotspot.

**SIM on beta 6, 29 December: PASS for the German card.** Read in slot 1, registered on LTE, mobile data connected; calls, SMS and data without Wi-Fi
not tested yet. A foreign prepaid card is read in both slots, also after swapping while running, but the networks refuse it (`denied`); its
provider says roaming must be enabled first.
**New, open:** a network scan (`NetworkRegistration.Scan`) returned its list, then `ofonod` aborted (`dbus_message_new_method_return` with
no message, called from `binderplugin.so`); systemd restarted it at once. Seen once. Choosing the operator by hand in Settings may do the same.
### Touch freeze: found and explained, 29 December

It came back on beta 6 and was examined live. **Cause:** the touch driver (`mss100`) kept one finger as pressed (slot 2, unchanged for
over five minutes, nobody touching). Mir's `SurfaceInputDispatcher::dispatch_touch` starts a gesture only when all fingers in the event are new, so
the system compositor dropped every tap: 41 taps arrived there, Lomiri got none. Lomiri was idle and healthy. The freeze of
28 December fits, but was not examined this way. Why the driver missed the release is not known.

- **Why it stayed:** the driver releases all fingers when its input device is closed (`mms_input_close`). LineageOS does that on Samsung
  phones with the display ([Power.cpp](https://github.com/LineageOS/android_hardware_samsung/blob/lineage-18.1/hidl/power/Power.cpp), `sec_touchscreen`/`enabled`).
  Our port never did: `enabled` stayed 1 with the display off, and so did the finger. None of nine official Samsung ports does it either.
- **Proof:** writing 0 and then 1 to `/sys/class/sec/tsp/input/enabled` released the finger, touch worked again at once.
- **Fix:** repowerd's documented hooks ([Repowerd](https://docs.ubports.com/en/latest/porting/configure_test_fix/device_info/Repowerd.html)):
  `RepowerdScriptPerfBoostScreenOff` writes 0, `Sustained` and `Interactive` write 1. Every way of turning the display on runs `Interactive`;
  the kernel ignores a repeated 1. The proximity sensor is a separate chip (STK3031), so calls should not be affected.
  **In the overlay; tested through the hooks on 29 December (below), not in a zip yet.**
- **If it happens on beta 6:** four or five fingers on the screen at once may release it (not tried); otherwise restart.

### Reported by the owner on beta 6, 29 December

**Waydroid notifications stay until swiped away: fixed, tested on the phone, not in a zip yet.** Waydroid's Android side hard-codes `isResident = true` for every
notification ([WayDroidService.java](https://github.com/waydroid/android_frameworks_waydroid/blob/lineage-20/services/java/id/waydro/server/WayDroidService.java)); four open
ones on the phone carried it. Since October 2026 Lomiri never closes the bubble of a resident notification
([lomiri-notifications!21](https://gitlab.com/ubports/development/core/lomiri-notifications/-/merge_requests/21)); before, the hint did nothing. The specification uses
the hint for what happens after an action is invoked. Measured with Waydroid's own flags: closes after 4.8 s without `resident`, still open after 14 s with it.
Fix (custom, one line): `notification_manager.py` in our Waydroid package no longer passes the hint, [patch](../../scripts/experiments/waydroid-notification-timeout.patch).
Remove it when Waydroid or Lomiri changes this. Trial at 16:55: the owner's Waydroid notifications went away by themselves, none left open.
First idea, dropped: Lomiri also ignores the hint's value (`false` counts as `true`, in two places). True, but not the cause here. Patch, test and
package build are in `cb6bdd3` for an upstream report.

**Wrong "minutes until full" on the lock screen: cause found, not fixed.** The kernel reports `current_now` in mA; the kernel documentation and
UPower expect µA. UPower discards the tiny value and guesses from the charge level: within 50 seconds it went from 8.3 hours to 33 minutes to
24.9 hours, at a steady 1 A. The kernel's own estimate was 70 minutes. All eight other UBports Samsung ports whose `sec_battery.c` was read report mA
too. The sister chip's kernel has the fix ([071](071-charging-time-and-wakes.md)). Correct place: `POWER_SUPPLY_PROP_CURRENT_NOW` and `_AVG` in `sec_battery.c`, times 1000 (needs a new kernel).

**Crackling at the start of Waydroid sounds, fine later: fixed, tested on the phone, not in a zip yet.** PulseAudio's debug log during the fault: Waydroid's stream was opened 424
times in under eight minutes, up to 5 times a second, almost every one after an underrun. Waydroid asks for a 21 ms buffer (1024 frames; its source intends 4 x 1024, but passes one
period as buffer size, [audio_hw.c](https://github.com/waydroid/android_hardware_waydroid/blob/lineage-20/audio/audio_hw.c)); the droid sink takes 80 ms at a time. After an underrun
the driver opens a new stream, which starts empty again. The newest vendor image offered is the installed one (2 April 2026).
Known workaround ([waydroid#714](https://github.com/waydroid/waydroid/issues/714), SteamOS-Waydroid-Installer): `export PULSE_LATENCY_MSEC 50` in an `.rc` in Waydroid's overlay; documented
PulseAudio setting, and the library in the vendor image knows it. A copy of the driver's write loop playing silence: without it 1-2 dropouts at the start, with 50, 100 or 200 none.
**Trial in Waydroid at 16:55:** Reels clean from the start (owner), 8 streams and 0 dropouts in the first minute; the same use shortly before had 187
restarts in two minutes. Shipped as `a50-waydroid-audio.conf` (tmpfiles, recreated at every boot; `waydroid init` leaves that folder alone). Longer use: open.

**Touch hooks: PASS on the phone, 17:12, not in a zip yet.** Recorded four times a second: 14 times display off, each time the touchscreen went off with it; it was
on again every time the display came on, also when switched every second and after six minutes of sleep without the cable (296 of 367 s
asleep). No finger stayed pressed with the display off. The owner also switched the display off with a finger on it. Before 16:25 the owner's tests ran without the
hooks. Not tested: a call (display off at the ear and on again).
**Mobile data with Wi-Fi off: PASS** (German card, LTE, default route `rmnet0`, page loaded). Waydroid sound: 12 streams, 0 dropouts so far.
The load average of 16 is 16 Samsung kernel threads in uninterruptible sleep; the CPU was 89% idle.

**Message field hidden behind the keyboard: fixed, tested by the owner with a changed copy of the app ("it works now"), package approved for beta 7. Custom.**
Since November Lomiri shrinks the focused app to fit above the keyboard. The Messaging app forbids that: `setMinimumSize(QSize(300, 600))` in
[messagingapplication.cpp](https://gitlab.com/ubports/development/core/lomiri-messaging-app/-/blob/a2d7a66b8a82ffd02f14bcf69a9960c2b85d90ec/src/messagingapplication.cpp#L168),
from 2023 and unchanged in the newest upstream version; the browser uses 160. On this screen 519 of 859 units remain above the keyboard. Protocol log of the installed app: `set_min_size(300, 600)`, last size
sent 600. A copy that differs only in this number (160): last size 519, equal to the top of the keyboard. Any phone with less than 600 units above the
keyboard should be affected. No upstream report or fix found in a search of UBports' issues and merge requests.
Not the cause: a busy app. An empty test page ended at 519 in all seven variants read, also when it was made slow. Only the empty new-message page was measured,
with the phone locked and the display held on; the owner then tried the copy by hand. Whether an SMS was sent was not stated.
The dialer has the same 300 x 600 and the clock asks for 560; neither was reported or changed. Contacts does not have this pair of numbers.
Package built ([run 52587504138](https://github.com/sadatdaniel/a50-ubuntu-touch/actions/runs/52587504138), sha256 `9ac3cd07…6b4e5`): apart from version and changelog only the program and a store screenshot differ from the installed one.
[Patch](../../scripts/experiments/messaging-minimum-height.patch), [package build](../../scripts/experiments/build-messaging-package.sh). Remove it when UBports lowers the value.
**Call:** made by the owner on beta 6; sound quality and the display at the ear not confirmed yet.

### Beta 7, 29 December: installed over beta 6, published 31 December

Commit `9887261`, `build_number` 11, `ubuntu-touch-a50-26.04-1.x-2026-12-29-beta7.zip`, sha256
`bf8b3254970a86b37e3109c9d589ff697816e887ccb1cf4a7ca1ebcfaabc6b23`. Same kernel, GSI and rootfs as beta 6. New: touchscreen off with the display,
Waydroid sound, Waydroid notifications, Messaging above the keyboard. Checked: all 7 locked packages and both overlay files in the image, zip
undamaged, full install with TWRP 3.7.1's own tools on loop devices (`test-installer.sh`): PASS, every partition read back. Install over beta 6, no Format Data.
**Way back:** the beta 6 zip `2793aab8…`, kept locally. The small-zip refusal tests were not repeated; the installer has not changed since beta 6.
**On the phone, 21:13:** dry run and `twrp install` OK (owner present); system `462ad399…`, dtb and boot read back equal to the zip; vendor, vbmeta, dtbo and recovery
unchanged. Up after 30 s, `build_number` 11, no crash, Wi-Fi reconnected, modem present, only avahi failed (known). All four fixes come from the image, the trial
mounts and test files are gone. Open: the owner uses each fix once from the image.
Building needs about 15 GB of free space on the PC: Docker's disk file grew by that much and filled the disk to 16 MB.

**First day, checked 30 December 21:45:** up 24.5 h, no crash, no service restarted; only avahi failed (known).

| Seen in the logs | Result |
|---|---|
| Hotspot over mobile data | pass: two sessions, about 8.6 h, about 4.5 GB passed on; battery about 8 to 9 % an hour, about 17 % an hour from 19:49 to 21:05 |
| Sleep on Wi-Fi, 01:00 to 11:00 | pass: 95 % asleep, 30 to 65 wakes an hour, battery 99 % to 94 % from 00:24 to 09:51 |
| Sleep with Wi-Fi on but no network, 14:05 to 15:22 | **weak:** woke about every 10 s (409 sleeps in the 14:00 hour, 78 % asleep), battery about 4.5 % an hour |
| Touchscreen switch | off with the display off; use after unlocking not confirmed by the owner yet |

The cause of the frequent wakes is not known. That window differed from the night in two ways: Wi-Fi had no network to join, and mobile data was in use.
Next check, unplugged and without hotspot: 15 minutes with Wi-Fi off, then 15 minutes with mobile data off. No Android figure to compare with.
Not used on beta 7 yet, so still open: Messaging and SMS, calls, Waydroid, forgetting the Wi-Fi network and adding it again.

**31 December, 22:00:** up 48 h, still no crash and no restarted service. The owner answers yes to Messaging, Waydroid, call (sound both ways, display off at
the ear), touch and battery. The logs show no Messaging, dialer or Waydroid start on beta 7 (the check does find them on beta 6), no call and no sent SMS,
and the hotspot on without a break since 30 December 15:22. So the first four are counted for beta 6 with the trial copies; two SMS arrived on beta 7.
The battery comparison is still open, and so is forgetting and adding the Wi-Fi network.

**31 December, 22:25, owner present, PASS:** network forgotten and added again (`connection-delete`, then `connection-add-activate`): saved for `wlan0`, connected after
12 s. Messaging: owner reports that it works, field above the keyboard. Waydroid: window after 6 s, Android ready after 42 s, owner reports that it works. No crash, no restarted service.
OpenStore stayed on its loading screen once: opened 15 s before the hotspot was switched off and 23 s before Wi-Fi was up; fine after closing and opening it again.
The phone reached its server in 2.2 s meanwhile, so probably the app does not repeat a request lost in a network change (not proven).

**Published 31 December, about 22:40, with the owner's OK:** [pre-release](https://github.com/sadatdaniel/a50-ubuntu-touch/releases/tag/26.04-1.x-2026-12-29-beta7) with the zip, `vbmeta.img` and `SHA256SUMS`, tag on
`9887261`. The two new packages and `boot-rtc-sync.img` are in `inputs-20261223`; the seven September releases are pre-releases now. Checked without a login:
all links, the README pictures and the hashes of the small files. The whole `fetch-release-inputs.sh` was not run again.

## Next

0. Beta 7 is on the phone. Still to try from the image: SMS out, a call, Waydroid sound and notifications. Then the wake test and the kernel with
   the charging time fix, both prepared in [071](071-charging-time-and-wakes.md).
1. **Test on the phone, owner present and with their OK:** Samsung's firmware, then the README word for word.
   This erases the phone and replaces the test phone's changed partitions. Do it with the version meant to become stable, so it is needed only once.
   The unpacked firmware needs roughly 5 GB on the PC (estimate).

Until step 1 passes, README and release must keep saying that installing from stock is untested.
