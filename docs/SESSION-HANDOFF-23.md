# Current session handoff 23 — 23 December 2026

Start here. Handoff 22 keeps the detailed kernel bisect and OTA history.
Check the live phone and disk before acting.

## Goal

An official UBports community port of Ubuntu Touch 26.04 for the Galaxy A50
(SM-A505F, Halium 11): UBports Installer, system-image OTA, everything
rebuildable from GitHub. Gates: [official-port-plan](official-port-plan.md).
Samsung vendor stays intact. Fingerprint is last; `agent.md` and
`first_contact.md` wait until the checklist is resolved.

## Phone, 23 December

Unchanged since 20 October: system-partition layout, rootfs `266d1fb8`, GSI
1585, boot `boot-rf2sp.img` `dc71ee9c…` (53624832 bytes), normal unified recovery
`b2c75255…`. Two long runs without a crash or OOM kill: 19 Oct–11 Nov and
19 Nov–9 Dec. Both ended in an orderly power-off at 2% battery. Idle drain
2–9 December: 65% to 2%, about 9% a day.

## Found and fixed in the repo today, not yet on the phone

| Problem | Cause | Fix |
|---|---|---|
| An OTA could never update our systemd units | initramfs `sync_dirs` copies `/etc/systemd` to userdata once and skips existing files | units moved to `/usr/lib/systemd` |
| GPS helper disabled | commit `3f95df9` (17 Oct) turned four `.wants` links into files | links restored |
| `logrotate.service` failed | `git archive` umask 0002 made files 0664 | `tar.umask=0022` |
| MTP never worked | Samsung's MTP driver has no `/dev/mtp_usb` | a50-halium `--standard-mtp` + udev rule |
| Power dialog lost "Restart to Recovery" | our `Dialogs.qml` was an old copy | patch rebased on upstream |

`build-device-tarball.sh` now checks links, modes and paths on its own output.

## Next: one recovery session (owner present, battery at least 40%)

Staged in `/home/phablet/a50-next` (recovery: `/data/user-data/phablet/a50-next`):
`boot-mtp.img` `bf3ed57b…`, `overlay-system.tar` `29ef98c8…`,
`apply-overlay-recovery.sh`. From recovery (root ADB), one line each:

```sh
mount /data; mkdir -p /tmp/s; mount -t ext4 /dev/block/by-name/system /tmp/s
N=/data/user-data/phablet/a50-next; K=/data/a50-kernel-test
sh $N/apply-overlay-recovery.sh $N/overlay-system.tar 29ef98c882f2bb2fc4dcef33bb60f9efc700c2039b7022560fd4eee06ac1d1d6 /tmp/s /data
sh $K/flash-boot-image.sh $N/boot-mtp.img bf3ed57ba0dcd07e3cebe2c3c581ed81c1d7ab487463c3d50fc2e2c881a12a71 dc71ee9c6cc8890847ecfe83f14cf623fe9d7155ea40c3594ae3520ee885da51 53624832
umount /tmp/s; umount /data
```

Kernel rollback: the same flash script with `$K/boot-rf2sp.img`, its hash, and
`bf3ed57b… 53624832` as the current image. Then check: zero failed units,
`a50-gnss-unblock` active, `/dev/mtp_usb` `root:plugdev`, MTP browsing and a file
copy from the PC with the phone unlocked, sound, suspend, USB ADB.

## Then: OTA 4 on the December rootfs

Upstream moved Lomiri from Mir 1 to **Mir 2** (Lomiri 0.6.90, `qtmir-qt5-mir2`).
Rootfs `f9c29f23…` (v532, archived in
[`inputs-20261223`](https://github.com/sadatdaniel/a50-ubuntu-touch/releases/tag/inputs-20261223))
makes 14 of our 20 packages obsolete. `tar` and `waydroid` stay. The four Lomiri
packages go too: MR 331 covers the window state, but the "Restart with several
apps open" fix is not upstream yet (draft 9), so expect that bug until it lands.
This is a large shell change. Rollback: before the OTA, in recovery, copy the
system partition to `/data/a50-ota-test/system-ota3.img` with `dd` and compare
hashes (5.1 GiB; 85 GB free). OTA 3 can also be reinstalled from
`inputs-20261017`. Method and test recovery: [065](experiments/065-system-partition-ota.md).
Recheck scaling, Recents, cutouts, camera, Waydroid and login.

## Upstream state

- Lomiri MR 331 (window state) merged 7 Dec. Waydroid PR 2516 fixes the fd leak
  (open). Ubuntu `tar` fix attached to LP #2166326, awaiting sponsorship.
- The Halium 11 GSI job has failed since about build 1592; the last good build is
  1591. Stay on 1585.
- Conventional kernel (gate 1) still hangs with Google clang; the porting team
  has not been asked yet (draft 8, owner posts).

## Host notes

About 20 GB free on C:. Verified duplicates of released files were deleted from
`dl/`; `fetch-release-inputs.sh` restores them. Preserve `a50-halium/out-aa*`
and other projects' Docker data.
