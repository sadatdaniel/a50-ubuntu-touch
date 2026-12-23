# 067: soak review, frozen units, MTP and the December rootfs

23 December 2026. Repo and offline work only; the phone was read, not changed.

## Soak (aa17-derived kernel `boot-rf2sp`, GSI 1585)

| Boot | Length | End |
|---|---|---|
| 19 Oct 22:55 – 11 Nov 03:03 | 22 days | orderly power-off, battery 2% |
| 19 Nov 19:33 – 9 Dec 15:00 | 20 days | battery 2%, power-off |

No core dumps in either journal. Kernel OOM kills are unknown: the journal does not
record kernel messages here (`ReadKMsg=no`). Only `logrotate` and `mtp-server`
failed. UPower history: 65% to 2% from 2 to 9 December, about 9% a day idle.
Waydroid's "Too many open files" count is unchanged at 4.

## Units an OTA cannot update

`/etc/systemd/{system,user}` are `synced` in UBports' `writable-paths`. The
initramfs `sync_dirs` copies them to `/userdata/system-data` and then skips every
file that exists there. Units shipped in our overlay under `/etc/systemd` were
therefore frozen at first install. They now live in `/usr/lib/systemd`.
`apply-overlay-recovery.sh` removes the frozen copies on this phone; it passed a
container test including refusal cases and a byte-exact undo.

## MTP

`mtp-server` opens `/dev/mtp_usb`. The kernel used Samsung's `f_mtp_samsung.c`
(`/dev/usb_mtp_gadget`, private ioctls), so the server failed in a loop on every
connection. Turning `CONFIG_USB_ANDROID_SAMSUNG_MTP` off builds the standard
`f_mtp.c`. CI build 51357676686; symbols differ from the running kernel only in
MTP code. Boot image `bf3ed57b…`. **Device test passed, 23 December:** 5 MiB copied both
ways with Windows, hashes equal; zero failed units.

## December rootfs

Official v532 (`f9c29f23…`): Lomiri 0.6.90 on Mir 2, nested on
`lomiri-system-compositor` through Wayland. The cohort falls from 20 packages to
`tar` and `waydroid`. **Installed the same day as OTA 4 and confirmed by the owner**
([handoff 23](../SESSION-HANDOFF-23.md)).
