# Upstream drafts (for the owner to post)

Each fix the A50 still carries as a package must reach upstream for the
official community-port route ([official-port-plan](official-port-plan.md)).
These texts were written with AI. **Do not paste them into UBports trackers or the forum**
while the [AI policy is open](official-port-plan.md#on-hold-ubports-ai-policy-checked-27-december-2026);
they are notes for the owner. Status column is updated when posted.

| # | Target | Status |
|---|---|---|
| 1 | rootfs-builder-debos: missing `qml-module-lomiri-action` (camera) | not needed: in the rootfs since December |
| 2 | rootfs-builder-debos: missing `libexiv2-27-compat` (camera) | not needed: camera app uses libexiv2 28 |
| 3 | rootfs-builder-debos: console-setup cache mtimes on RO root | draft |
| 4 | lomiri-system-settings: lock-security page QtQuick import | not needed: upstream returned to RegExpValidator |
| 5 | Launchpad #2166326: tar on kernels without openat2 | not needed: fix attached 11 Dec, awaiting sponsorship |
| 6 | UBports waydroid packaging: `X-Lomiri-Single-Instance` | draft |
| 7 | waydroid/waydroid#2357: close foreground_pipe descriptors | not needed: PR 2516 opened 19 Dec |
| 8 | UBports porting team: tools-built kernel hangs with Google clang | not needed: the tools' GCC build boots (23 Dec) |
| 9 | lomiri: closeAllWindows iterates a list it modifies | draft (MR) |
| 10 | lomiri: screenshot from the power dialog aborts the session | draft (MR) |
| 11 | lxc-android-config: apparmor.service fails without `build_number` | draft (issue/MR) |
| 12 | mateosalta/cuddly-bassoon (YouTube app): far too large on Mir 2 | posted: mateosalta/cuddly-bassoon issue 61 |
| 13 | adaptation build tools: recovery DTBO dropped for boot header version 1 | draft (MR) |
| 14 | lxc-android-config: `zram-touch.service` never starts | draft (issue/MR) |
| 15 | lomiri-messaging-app: minimum size 300 x 600 keeps the message field behind the keyboard | no active report on 29 December; the owner may write a new issue in their own words, AI help named; facts in [070](experiments/070-install-from-stock.md) |
| 16 | XDA: release thread in the A50 ROM section | **AI-written posts are banned** ([rule 15](https://xdaforums.com/t/xda-developers-forum-rules.4200559/), read 31 December); one moderator also objects to fully AI-made ROMs. Owner asks a moderator first, then writes the thread in their own words. No Ubuntu Touch thread for the A50 found |

---

## 1. Camera app cannot start: Qt5 Lomiri.Action missing

On Ubuntu Touch 26.04 (daily rootfs, rootfs-builder-debos e117d0f4) the
preinstalled camera app (camera.ubports 4.1.1) exits:
`camera-app.qml:21:1: module "Lomiri.Action" is not installed`. The rootfs
ships only `qml6-module-lomiri-action`. Installing the existing signed
`qml-module-lomiri-action` + `liblomiri-action-qt1` (1.2.2+0~20260619091020.22)
fixes it. Suggest adding `qml-module-lomiri-action` to the 26.04 seed.
Tested on Samsung Galaxy A50 (Halium 11 community port).

## 2. Camera plugin needs libexiv2.so.27

The camera app's `libcamera-qml.so` links `libexiv2.so.27`, which 26.04's
exiv2 no longer provides. The archive already has `libexiv2-27-compat`
(0.27.6-1ubports1+0~20260529190549.1); adding it to the seed (or rebuilding
the plugin against the current exiv2) makes the camera load.

## 3. console-setup.service fails on read-only system-partition installs

In the 26.04 rootfs tarball, `/etc/console-setup/cached_setup_terminal.sh` and
`/etc/default/console-setup` have the same whole-second mtime. The
`console-setup.sh` test `cached_setup_terminal.sh -nt /etc/default/console-setup`
is therefore false, so it runs `setupcon --save`, which fails on the read-only
system partition ("Read-only file system"); the unit ends failed. Suggest
touching the cached files after generating them in the build (or running
`setupcon --save-only` last). A50 port workaround: set the cache 1 s newer.

## 4. lomiri-system-settings: lock security page fails to load

Commit 73e06e78 (Qt6 preparation) switched the security page to
`RegularExpressionValidator`/`regularExpression` but kept `import QtQuick 2.4`;
RegularExpressionValidator needs QtQuick ≥ 2.14 under Qt5, so the page errors
and the change-password dialog cannot open. Raising that page's import to
QtQuick 2.14 fixes it without other changes (A50 package `+a50qtquick.1`,
tested PIN/passphrase/swipe transitions).

## 5. Launchpad #2166326 (tar, comment)

Additional data point: on Halium devices with Linux 4.14 (no openat2), 26.04 tar
fails extracting nested paths (e.g. `dpkg-deb -x`, OTA and Libertine use). Building
the current source with `ac_cv_func_openat2=no` keeps gnulib's runtime ENOSYS
fallback; the rebuilt package passes the 222 upstream tests and an ENOSYS
seccomp reproducer. A runtime fallback in the shipped package would fix all
older-kernel Ubuntu Touch devices.

## 6. UBports waydroid packaging: single-instance launcher entries

Waydroid regenerates app `.desktop` files on every session start. Without
`X-Lomiri-Single-Instance=true`, Lomiri treats each launch as a new instance
and the shared Waydroid window flashes and vanishes. Proposed change in
`tools/services/user_manager.py` (makeWaydroidDesktopFile): write the key and
overwrite instead of remove/recreate (patch:
`scripts/experiments/waydroid-lomiri-single-instance.patch`). Tested across
reboots and repeated close/reopen on the A50.

## 7. waydroid/waydroid#2357 (PR)

Wrap the select loop of `tools/helpers/run_core.py` `foreground_pipe()` in
`with selectors.DefaultSelector() as sel, process.stdout:` so the epoll and the
pipe are closed on every exit. Regression: 200 calls with GC disabled leak
400 fds before, 0 after (`scripts/experiments/test-waydroid-foreground-pipe-fds.py`).
Patch: `scripts/experiments/waydroid-foreground-pipe-close.patch`.

## 8. Porting team: Samsung Exynos 9610 kernel hangs only when built with Google clang

Galaxy A50 (SM-A505F, Halium 11, Ubuntu Touch 26.04 community port in progress).
Kernel: FreshROMs Mint 4.14.194 tree plus our patches. Built by
halium-generic-adaptation-build-tools `build.sh`, it hangs at the Samsung logo
before the first printk. S-Boot's last_kmsg ends at "Starting kernel...", and
nothing reaches ramoops. The same source and `.config` built with Proton
clang 13 boots and works (audio, sleep, AppArmor, OTA via
system-image-upgrader). One variable per boot test:

| Build | Result |
|---|---|
| Google clang r383902 (11), r416183b (12), r450784e (14), ThinLTO | hang |
| Google clang 12 without LTO | hang |
| Google clang 14 with PLATFORM_VERSION matched (ANDROID_VERSION 120000) | hang |
| Google clang 14 at -O2 instead of the tree's -O3 | hang |
| Proton 13 + integrated assembler (LLVM_IAS=1) | boots |
| Proton 13 + the LLVM=1 build-fix commits | boots |
| Proton 13 front end + Google LLD 14 (ThinLTO codegen + link) | boots |

The remaining difference is Google clang's front end/middle end. A
compile-command diff of the early objects shows only Polly (Proton only) and
`-fmerge-constants`/`--param=allow-store-data-races=0` (newer clang). Questions:
are Exynos 9610/9611 or other Samsung 4.14 ports known to need a specific
clang? Is there a supported way for a port to select a different clang in the
tools (`deviceinfo_kernel_clang_*` only offers Google prebuilts)? Kernel branch
and build evidence: github.com/sadatdaniel/android_kernel_samsung_exynos9610_mint
(`halium-a50-ut-llvm`), a50-ubuntu-touch docs/SESSION-HANDOFF-22.md.

## 9. lomiri: closeAllWindows() iterates a list that close() modifies (MR)

**Do not submit: UBports has its own fix**,
[lomiri!387](https://gitlab.com/ubports/development/core/lomiri/-/merge_requests/387)
(20 December 2026, open, build passes, needs a rebase). It fixes the same loop and
three more crashes on logout and shutdown, and says it "seems to also fix reboots
that were cancelled and only restarted Lomiri". Seen again on the A50 on 26 December
(Restart with Clock and Settings open, SIGSEGV). Test build for 26.04:
`26.04-1.x_-_PR_lomiri_387`. Our text below is kept for reference.

`TopLevelWindowModel::closeAllWindows()` loops over `m_windowModel` while
`win.window->close()` can synchronously remove entries (still so on main,
`bc4949e`, 23 Dec 2026). With several apps open, Restart from the power dialog crashed
Lomiri on the Galaxy A50. Snapshot the window ids, look each one up again before
closing it, and emit `closedAllWindows()` only after the loop. Patch:
`scripts/experiments/lomiri-close-all-windows.patch` (applies unchanged to
`bc4949e`). Tested with four apps open, twice, with zero Lomiri restarts.
Seen again on Lomiri 0.6.90 / Mir 2 (23 Dec 2026, six apps, SIGSEGV).

How to submit, per docs.ubports.com (bug reporting, code changes): first an issue
in `gitlab.com/ubports/development/ubuntu-touch` after searching for duplicates,
then a merge request to Lomiri that links it, with a test in the existing
`tests/plugins/WindowManager/tst_TopLevelWindowModel.cpp`. Same symptom on the
forum: <https://forums.ubports.com/topic/4768/problem-with-shutdown-poweroff/2>,
<https://forums.ubports.com/post/63938>.

## 10. lomiri: taking a screenshot from the power dialog aborts the session (MR)

**Do not submit: already proposed** as
[lomiri!361](https://gitlab.com/ubports/development/core/lomiri/-/merge_requests/361)
(draft, open, 23 October 2026; delays the capture with a timer). The overlay copy of
`Dialogs.qml` can go once a fix is in the official image.

In `qml/Components/Dialogs.qml` the Screenshot button calls `powerDialog.hide()`
inside its own `onClicked`, destroying QML content whose handler is still on the
stack ("Object destroyed while one of its QML signal handlers is in progress");
the session later aborts in `QQmlData::destroyed`. Deferring both calls with
`Qt.callLater` fixes it. Patch:
`scripts/experiments/lomiri-screenshot-dialog-defer.patch` (applies unchanged to
`bc4949e`).

## 11. lxc-android-config: apparmor.service fails when channel.ini has no build_number

`wipe-aa-cache-on-channel-switch.py` (ExecStartPre of `apparmor.service`) logs
"Current system is not system-image based. Skip all processing" and then returns
1, so systemd never starts `apparmor.service` and no profile is loaded: every app
runs unconfined. It triggers on any image without `build_number`, including those
made by `prepare-fake-ota.sh` (halium-generic-adaptation-build-tools), the
documented local OTA test. Suggested fix: return 0 in that branch, and let
`prepare-fake-ota.sh` write `build_number` as system-image-server does. Seen with
`1.1+0~20261124120128.51+ubports26.04.1~1.gbpa169c1` on the Galaxy A50.

## 12. YouTube app: everything is about 2.5 times too large on Ubuntu Touch 26.04 (Mir 2)

Repository: `mateosalta/cuddly-bassoon`. Version 7 from the OpenStore sets
`QT_SCALE_FACTOR` to `2.5` (visible in the binary; `main.cpp` on GitHub has a
similar line commented out). On 26.04 Lomiri runs on Mir 2 and clients get their
scale from the Wayland output, 2.625 on the Galaxy A50, so the app is scaled
twice. Suggested fix: do not set `QT_SCALE_FACTOR` when `GRID_UNIT_PX` is unset;
the Mir 2 session wrapper removes that variable, Mir 1 sessions still have it.

## 13. halium-generic-adaptation-build-tools: recovery DTBO is dropped for header version 1

`make-bootimage.sh` passes `--recovery_dtbo` for the recovery image, but only sets
`--header_version` when `deviceinfo_bootimg_header_version` is 2 or more (or 0 with
a DT). For version 1, mkbootimg falls back to header version 0, which has no field
for the block and leaves it out without a warning. Checked with AOSP's current
`mkbootimg.py`: the same call gives 12288 bytes without and 712704 bytes with
`--header_version 1` for a 700000-byte DTBO. Suggested fix: pass
`--header_version 1` in the recovery section when the device uses version 1.
Affects devices launched with Android 9, such as the Galaxy A50. Seen at `7dd99e0d`;
unchanged on `main` (`585716f6`).

## 14. lxc-android-config: zram-touch.service requires a unit that does not exist

`zram-touch.service` has `Requisite=android-lxc-config.service` and the same name in `After=`; the unit is
`lxc-android-config.service`. So it stays inactive on every start, and a device whose Android side only sets the zram size
gets no swap. Suggested fix: correct the name in both lines. Seen on the 26.04 daily of 23 December 2026, Galaxy A50.
