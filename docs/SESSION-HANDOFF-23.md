# Current session handoff 23 — 23 December 2026

Start here. Handoff 22 keeps the detailed kernel bisect and OTA history.
Check the live phone and disk before acting.

## Goal

An official UBports community port of Ubuntu Touch 26.04 for the Galaxy A50
(SM-A505F, Halium 11): UBports Installer, system-image OTA, everything
rebuildable from GitHub. Gates: [official-port-plan](official-port-plan.md).
Samsung vendor stays intact. Fingerprint is closed by the owner
(23 December): not supported, no further work. `agent.md` and `first_contact.md` wait until the checklist is resolved.

**27 December: the official route is on hold** until UBports votes on its AI policy, see
[the plan](official-port-plan.md#on-hold-ubports-ai-policy-checked-27-december-2026). Until
then: stability work and the TWRP zip.

**On the phone since 29 December:** beta 7 of the TWRP zip (`build_number` 11, daily of
23 December, kernel `c8693ff4…`), Samsung's original `vendor` and **TWRP on the recovery partition**, so OTA updates need the
UBports recovery (`b2c75255…`) back first. Known issue: dull sound in videos, upstream. Tests and way back:
[069](experiments/069-beta-zip.md). **[Beta 7 is published](https://github.com/sadatdaniel/a50-ubuntu-touch/releases/tag/26.04-1.x-2026-12-29-beta7) since 31 December** as a pre-release, with `vbmeta.img`; no release is marked "Latest". The phone was never reset to Samsung's firmware, so installing from stock is unproven, and the release says so:
[070](experiments/070-install-from-stock.md). Since beta 3 the zip brings its own `dtb`, stops two Knox services and refuses other
ROMs' vendor; beta 4 adds the zram swap that used to come from Mint's `vendor` files; beta 5 adds UBports' open fix for Restart and Power off.
Our own `vbmeta.img` is on the phone since 28 December and works. **Clean install of beta 5
the same day: works except Wi-Fi**, saved for the wrong device (`p2p0`); fixed in beta 6, installed over it the same evening.
**Beta 7 is on the phone since 29 December, 21:13** (`build_number` 11, `bf8b3254…`, way back beta 6): touchscreen off with the display (tested), Waydroid notifications and Waydroid sound (both tested), message field above the keyboard (Messaging package, tested as a copy); details and the
wrong charging time: "Reported by the owner on beta 6" in 070.
Next: two short tests prepared on 1 January 2027, the causes of the frequent wakes and a kernel with the charging time fix
([071](experiments/071-charging-time-and-wakes.md)); then the test from Samsung's firmware with the README word for word ("Next" in 070). Results and way back in 070. Do not use the official daily of 26 December: Lomiri
does not start in it.

## Phone, 23 December

Unchanged since 20 October: system-partition layout, rootfs `266d1fb8`, GSI
1585, boot `boot-rf2sp.img` `dc71ee9c…` (53624832 bytes), normal unified recovery
`b2c75255…`. Two long runs without a crash: 19 Oct–11 Nov and
19 Nov–9 Dec. Both ended in an orderly power-off at 2% battery. Idle drain
2–9 December: 65% to 2%, about 9% a day.

## Found and fixed in the repo today, installed 23 December

| Problem | Cause | Fix |
|---|---|---|
| An OTA could never update our systemd units | initramfs `sync_dirs` copies `/etc/systemd` to userdata once and skips existing files | units moved to `/usr/lib/systemd` |
| GPS helper disabled | commit `3f95df9` (17 Oct) turned four `.wants` links into files | links restored |
| `logrotate.service` failed | `git archive` umask 0002 made files 0664 | `tar.umask=0022` |
| MTP never worked | Samsung's MTP driver has no `/dev/mtp_usb` | a50-halium `--standard-mtp` + udev rule |
| Power dialog lost "Restart to Recovery" | our `Dialogs.qml` was an old copy | patch rebased on upstream |

`build-device-tarball.sh` now checks links, modes and paths on its own output.

## Recovery session, 23 December 16:35: overlay and MTP kernel installed

The steps below ran without errors (57 files backed up, 16 added). First boot:
`systemctl is-system-running` = running, **zero failed units**, GPS helper
active, all A50 units loaded from `/usr/lib/systemd`, sound sinks present,
AppArmor Y. `/dev/mtp_usb` is `root:plugdev` and
`mtp-server` runs. Windows loaded its MTP driver in mode `mtp` (1209:0002).
The server hides storage until the phone is unlocked (`server.cpp`).
**MTP confirmed:** 5 MiB copied from Windows to the unlocked phone and back in 7 s,
SHA-256 equal on PC, phone and return copy. The owner confirms sound and wake-up.
The setting is now in both kernel branches (`halium-a50-ut` `215899d3`,
`halium-a50-ut-llvm` `8bc99d50`). **Still open:** GPS fix outdoors, suspend
without USB, Windows shows the phone as "Generic Device".

- A PC that saw the old kernel in `mtp_adb` mode (1209:0003) keeps "no MTP
  descriptor" for that ID: `HKLM\SYSTEM\CurrentControlSet\Control\usbflags\120900030414`,
  `osvc = 00 00`. Not a phone fault; other PCs are unaffected.
- To test `mtp` mode (no ADB) remotely, first start a `systemd-run --user
  --on-active=80` timer that sets `charging_only_adb` again.
- Leftover from an old experiment, harmless:
  `/etc/systemd/system/waydroid-container.service.d/50-a50-nocamera.conf` calls a
  helper that no longer exists. Remove it from
  `/data/system-data` in the next recovery session.

### Steps used

Staged in `/home/phablet/a50-next` (recovery: `/data/user-data/phablet/a50-next`):
`boot-mtp.img` `bf3ed57b…`, `overlay-system.tar` `f3b67917…`,
`apply-overlay-recovery.sh`. From recovery (root ADB), one line each:

```sh
mount /data; mkdir -p /tmp/s; mount -t ext4 /dev/block/by-name/system /tmp/s
N=/data/user-data/phablet/a50-next; K=/data/a50-kernel-test
sh $N/apply-overlay-recovery.sh $N/overlay-system.tar f3b67917493625e4edddd5deaa331db326793df66e2570446298aab8ec1b5d38 /tmp/s /data
sh $K/flash-boot-image.sh $N/boot-mtp.img bf3ed57ba0dcd07e3cebe2c3c581ed81c1d7ab487463c3d50fc2e2c881a12a71 dc71ee9c6cc8890847ecfe83f14cf623fe9d7155ea40c3594ae3520ee885da51 53624832
umount /tmp/s; umount /data
```

Kernel rollback: the same flash script with `$K/boot-rf2sp.img`, its hash, and
`bf3ed57b… 53624832` as the current image. Then check: zero failed units,
`a50-gnss-unblock` active, `/dev/mtp_usb` `root:plugdev`, MTP browsing and a file
copy from the PC with the phone unlocked, sound, suspend, USB ADB.

## OTA 4 installed, 23 December 17:01

Installed in about two minutes after a verified copy of the old system partition
(`/data/a50-ota-test/system-ota3.img`, `66013710…`, identical to the partition,
mounts read-only). Lomiri 0.6.90 on Mir 2 starts, the owner can unlock, scale is
2.625 (grid unit 21), sound sinks, Wi-Fi and all A50 units are up, user files are
unchanged. **One defect, fixed the same day:** `apparmor.service` failed, so apps ran unconfined. Our
version tarball lacked `build_number` (as does UBports' `prepare-fake-ota.sh`), and
a new upstream pre-start check exits 1 without it (draft 11).
`prepare-local-ota.sh` now requires `BUILD_NUMBER`. Repaired on this
phone from recovery by adding `build_number: 4` to `/etc/system-image/channel.ini`
on the system partition: zero failed units, profiles enforcing, no denials. Next local OTA: `BUILD_NUMBER=5`.
User data compared as root before and after: identical counts. **Owner checks
passed 23 December:** size and cutout, Recents, camera, Waydroid, sound, screen
off and wake. Logs: no failed unit or crash; click apps run in
enforce mode. Not tested: Restart with several apps open (draft 9), suspend with
USB unplugged.

- The `youtube-web` 7 click is far too large: its binary sets
  `QT_SCALE_FACTOR=2.5`, on top of the 2.625 Wayland scale of Mir 2. An app bug on
  every Mir 2 device (draft 12); youtube.com in Morph is a workaround.
- Reproducibility: `device_a50.tar.xz` rebuilt from a fresh public clone of
  `54afb25` and the release images is byte-identical (`db3b79a1…`). The OTA
  rootfs is rebuilt from pinned inputs but is not byte-identical (timestamps,
  Python caches). Both installed files are in `inputs-20261223`.

**Rollback:** `dd if=/data/a50-ota-test/system-ota3.img of=/dev/block/by-name/system
bs=4M` in recovery; boot stays `boot-mtp.img`.

## Gate 1: kernel compiler, conventional options first

Checked 23 December (rule 1). The porting guide: leave out
`deviceinfo_kernel_clang_compile` to build with GCC; LTO "is broken" for most old
kernels. Official ports: the Samsung Exynos port (Galaxy S7) and Fairphone 3 use the
tools' GCC; most Android 10/11 ports use Google clang with GNU binutils and no LTO.
None of 15 checked brings its own compiler. We had only tried Google clang with
LLVM and Proton. Order:

1. **GCC** (branch `conventional-gcc`), as the guide and the S7 port. All files
   compile with the tools' GCC 4.9 after small fixes in `halium-a50-ut-llvm`:
   `-mcpu` through `cc-option` (`a4cd439a`), `-Wno-error` as in the tree's own
   build (`0936799b`), `gnu_toolchain.config` (GNU ld, no LTO, no RELR;
   `39076454`), LZ4 without its never-built GCC fast loop (`91f80cf7`), a
   clang-only warning flag (`aa5f0d0f`), and `ARCH_SUPPORTS_INT128` only for GCC 5+
   as upstream `fb8722735f50` (`9474967d`). **Run 51397591435
   builds completely.** Against the Proton build of the same tree: only compiler and
   linker options differ in `.config`, same exported symbols, all 327 driver match
   strings present. 56.5 MB in memory, clear of the initrd (`0x89000000`) and
   reserved regions. **It boots (23 December,
   19:07):** system `running`, zero failed units, no BUG/Oops/WARNING in `dmesg`.
   Owner confirms touch, sound, camera photo and video, Gallery playback and
   Waydroid. Bluetooth is up and a low-energy scan sees devices; pairing is not
   tested yet. The GNSS firmware loads; no satellite fix indoors, so Weather has no
   location. **Sleep works:** 124.5 of 155.8 minutes asleep after
   unplugging, no restart (`CLOCK_BOOTTIME` minus `CLOCK_MONOTONIC`). Battery 99% to
   95% in that time with some use; compare a full idle night with the earlier 9% a day. A "format not supported" video was an
   unfinished 3 October recording from before the camera fix. Commands, in recovery (`N`, `K` as below):

   ```sh
   sh $K/flash-boot-image.sh $N/boot-conv-gcc.img 47e5fe5a10b5b8d023a18edd0d44d3456a84e720df6d8f257285bf51fe2dc72b bf3ed57ba0dcd07e3cebe2c3c581ed81c1d7ab487463c3d50fc2e2c881a12a71 53624832
   # back to the working kernel:
   sh $K/flash-boot-image.sh $N/boot-mtp.img bf3ed57ba0dcd07e3cebe2c3c581ed81c1d7ab487463c3d50fc2e2c881a12a71 47e5fe5a10b5b8d023a18edd0d44d3456a84e720df6d8f257285bf51fe2dc72b 53825536
   ```
2. **Google clang + GNU binutils**, no LTO, as most Android 10/11 ports. Run
   39165242393 failed because GNU as 4.9 rejects the tree's clang `-march` flags.
3. **Fallback, custom, needs the owner's OK:** Proton clang 13 through the
   `build.sh` wrapper (branch `conventional-proton`). The wrapper is supported
   (`ADAPTATION_TOOLS_USE_BUILD_WRAPPER`); a private compiler has no precedent. Built
   in run 51386915486, same 9610 built-in symbols as the running kernel, not booted.

Boot test of option 3, in recovery (`N=/data/user-data/phablet/a50-next`, `K=/data/a50-kernel-test`):

```sh
sh $K/flash-boot-image.sh $N/boot-conv-proton.img ed94107ae4d616c70ece792f07dd694d7a9feb58afa415f9fdc9f0a58a4efaeb bf3ed57ba0dcd07e3cebe2c3c581ed81c1d7ab487463c3d50fc2e2c881a12a71 53624832
# back to the working kernel:
sh $K/flash-boot-image.sh $N/boot-mtp.img bf3ed57ba0dcd07e3cebe2c3c581ed81c1d7ab487463c3d50fc2e2c881a12a71 ed94107ae4d616c70ece792f07dd694d7a9feb58afa415f9fdc9f0a58a4efaeb 48240640
```

## Gate 4: recovery image from the tools (do not flash yet)

The `recovery.img` of run 51397591435 has the running kernel, but header version 0
and no `recovery_dtbo`; the working `recovery-rf2-h14-572d.img` has header 1 and
one of 8 MB. Whether S-Boot needs it is not known. Findings:

- The kernel tree builds the same six overlays (`exynos9610-a50_swa_open_00` to
  `_04` and `_06`, GPL source) with the same board revisions as the TWRP dump's
  DTBO. No Samsung binary is needed.
- `deviceinfo_dtbo` cannot store those revisions (`custom0`, `custom1`; the list is
  in the tree's `dtbo_exynos.cfg`). `deviceinfo_prebuilt_dtbo` with
  `deviceinfo_skip_dtbo_partition="true"` can, as in the guide: build the file once
  from source with `mkdtboimg.py cfg_create`.
- The tools drop the block for header version 1 (draft 13). That must be fixed or
  worked around first.

A failed recovery is harder to undo than a failed boot image: the running system
has no root ADB. Prepare the way back (owner's sudo script) before testing.

## Power off and Restart with several apps open: goes upstream

23 December, 18:05: Power off with six apps open restarted Lomiri instead (SIGSEGV,
same signature as [055](experiments/055-restart-close-all-windows.md)). A general
Lomiri bug: BQ and Volla users report it on the UBports forum, and the known
workaround is to close all apps first. The docs send such fixes upstream, so this
goes there (draft 9). A QML workaround in the overlay was written and reverted the
same day (`76ce736`); do not reinstate it without the owner's OK.

**26 December:** seen again (Restart, two apps open). UBports now has its own fix:
[lomiri!387](https://gitlab.com/ubports/development/core/lomiri/-/merge_requests/387),
open since 20 December. Do not send draft 9; wait for the merge, then take a newer
official rootfs. Until then: close all apps before Restart or Power off.

Its test build was simulated on the phone, not installed. The documented
`ubports-qa install lomiri 387` cannot work (its CI lookup returns 404); the
repository name does: `ubports-qa install 26.04-1.x_-_PR_lomiri_387`. That would
change 16 packages: Lomiri (built from a slightly older base than ours), and also
NetworkManager, repowerd, QtMir and others from the daily archive. It would replace our `waydroid` with
the unpatched one and overwrite the overlay's `Dialogs.qml`. Not worth it while the clock
and sleep test runs. If the merge takes long, install only the four Lomiri packages
(`lomiri`, `lomiri-common`, `lomiri-greeter`, `lomiri-qt5-mir2`), put
`Dialogs.qml` back, and report the result on the merge request (owner's OK for both).

**28 December:** the owner reports it again on beta 4 and had to force the restart with the buttons. In the journal of
27 December, 22:14:17, Restart with apps open: `lomiri-full-greeter.service` SIGSEGV. lomiri!387 was rebased on
27 December (`882b622e`), is still open, and its new pipeline failed (reason not readable without a login). Its test repository
still has the build of 20 December, made from Lomiri 0.6.2, older than our 0.6.90, so do not install that one. The four
commits apply cleanly to our exact version (`bc4949e`, checked with `git apply --check`, not built). Option: build our Lomiri
version plus these four commits for beta 5, and drop it when an official build has the fix. **Done the same day with the
owner's OK:** beta 5 is built and passed all checks off the phone, on the phone since 28 December (**Restart and Power off with four apps open: both PASS**), see [070](experiments/070-install-from-stock.md).

**Owner's decision, 23 December:** keep the overlay's `Dialogs.qml` (screenshot
crash, draft 10) until UBports accepts that fix, then delete the file. Until then,
compare it with upstream at every rootfs update: an old copy once lost "Restart to
Recovery".

## Beta zip for TWRP, 26 December

One zip for every SM-A505F, installed like LineageOS and updated by installing a newer
one. Installer, storage variants, tests and the phone test plan:
[069](experiments/069-beta-zip.md). Not installed on a phone and not published. The owner
does not want an automatic GitHub build for now.

## How OTA 4 was built

Upstream moved Lomiri from Mir 1 to **Mir 2** (Lomiri 0.6.90, `qtmir-qt5-mir2`).
Rootfs `f9c29f23…` (v532, archived in
[`inputs-20261223`](https://github.com/sadatdaniel/a50-ubuntu-touch/releases/tag/inputs-20261223))
makes 14 of our 20 packages obsolete. `tar` and `waydroid` stay. The four Lomiri
packages go too: MR 331 covers the window state, but the "Restart with several
apps open" fix is not upstream yet (draft 9), so expect that bug until it lands.
This is a large shell change. **Built, not installed:** `dl/ota-update4/`
(`prepare-local-ota.sh`, `FORMAT=1`): rootfs `ba2c6905…`, device tarball
`db3b79a1…` (commit `54afb25`, boot-mtp, recovery 572d), GSI 1585. Checked
offline: 1657 packages all `install ok installed`, no official path lost, and
upstream changed no existing unit in `/etc/systemd` since October (four added).

Run it only after the session above: `apply-overlay-recovery.sh` is what removes
our frozen `/etc/systemd` copies, and an OTA cannot. Then, in recovery:

1. Rollback copy: `dd if=/dev/block/by-name/system of=/data/a50-ota-test/system-ota3.img bs=4M`,
   then compare `sha256sum` of both (5.1 GiB; 85 GB free). Return path: `dd` it
   back and flash `boot-mtp.img` or `boot-rf2sp.img`.
2. Flash the test recovery with `flash-recovery-image.sh dl/recovery/recovery-TEST-nosig.img`
   (`36cc0fd6…`, current `b2c75255…`, 60893184 bytes) and reboot to recovery.
3. Push `*.tar.xz`, `*.asc` and, last, `ubuntu_command` to `/cache/recovery/`;
   compare with `SHA256SUMS`; `adb reboot recovery`. The update puts the normal
   recovery back by itself.
4. Check: scaling, Recents, cutouts, camera, Waydroid, login, sound, suspend.

## Night of 23 to 24 December: health check

- 13 h up, 91% asleep, 0 failed units, no crash files found, no kernel errors in the part of
  the log still available.
- Unplugged with Wi-Fi, Waydroid and about ten apps open: 99% at 22:04, 91% at 05:29 and
  still 91% in the morning. That is about twice the 9% a day of 2 to 9 December; not
  the same conditions, cause not proven. Wi-Fi caused 8 of the 17 wakes still in the kernel log.
- **New bug:** the clock is about 0.6 s ahead after every wake, which also shortens the
  journal to a few hours: [068](experiments/068-clock-jump-after-sleep.md).
- Load average of 17 is harmless: 16 vendor kernel threads wait in state D, CPU 98% idle.
- Both SIM slots are empty (the card was moved), so calls, SMS and data are untested on
  the GCC kernel.

**Kernel on the phone since 26 December 14:11:** `boot-rtc-sync.img` `c8693ff4…`, branch
`halium-a50-ut-rtc-sync`, with the upstream clock fix. Night test read on
27 December: drift down from about 21 s to 1 s per hour and the journal keeps days again, but
the 5 s limit was missed (17.4 s in 17.8 h). Keep this kernel; the two commits are not merged
into `halium-a50-ut-llvm` yet. Results, commands and the way back:
[068](experiments/068-clock-jump-after-sleep.md). It replaced `boot-rtc-sleep.img`, which
did not fix the clock.

Battery 24 to 26 December, unplugged: 99% to about 78% in 48 h, 94% asleep, about 11% a day.

## Reading the kernel log

Use `adb shell dmesg` (works without root). `journalctl -k` is always empty here:
UBports sets `ReadKMsg=no`. Earlier "no kernel warnings" and "no OOM" statements that
relied on it, including the October to December soak, are unproven.

## Upstream state

- Lomiri MR 331 (window state) merged 7 Dec. Waydroid PR 2516 fixes the fd leak
  (open). Ubuntu `tar` fix attached to LP #2166326, awaiting sponsorship.
- The Halium 11 GSI job has failed since about build 1592; the last good build is
  1591. Stay on 1585.
- Conventional kernel (gate 1) still hangs with Google clang; the porting team
  has not been asked yet (draft 8, owner posts).

## Host notes

About 18 GB free on C:. Three old rootfs files (8 Sep, 23 Sep, 2 Oct) were deleted
with the owner's approval on 23 December; nothing uses them. Verified duplicates of released files were deleted from
`dl/`; `fetch-release-inputs.sh` restores them. Preserve `a50-halium/out-aa*`
and other projects' Docker data.
