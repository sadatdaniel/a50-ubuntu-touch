# The recovery-flashable installer

UBports' GSI ports ship `boot.img` + `ubuntu.img` and tell you to run
`fastboot flash`. The Galaxy A50 has **no fastboot mode**: its bootloader is
Samsung's S-Boot, which speaks Odin's protocol and only accepts signed Samsung
tarballs. A custom recovery is the only way to write arbitrary images, and TWRP
is well tested on this device — so this port's equivalent of the fastboot
sequence is a flashable zip.

It writes what the fastboot sequence would write, and nothing else:

| | |
| --- | --- |
| `rootfs.img` | the `system` partition, found by name, at least as large as the image |
| `dtb.img` | the `dtb` partition: S-Boot reads the kernel's device tree from there, not from `boot` |
| `boot.img` | the `boot` partition, found by name, checked to be exactly 57,671,680 bytes |

`vendor`, `efs`, `modem`, `recovery` and the bootloader are not touched. `/data` is
kept, so a newer zip installs over an older one. Ubuntu Touch runs against Samsung's
own stock Android 11 `/vendor`.

## Layout

| | |
| --- | --- |
| `META-INF/com/google/android/update-binary` | what TWRP executes. Unpacks one file and hands over |
| `META-INF/com/google/android/updater-script` | a stub, present only because some recoveries look for it |
| `install/a50-install.sh` | the install itself |

`a50-install.sh` is separate so it can be read, reviewed and run outside a
recovery:

```sh
A50_DRYRUN=1 A50_ZIP=/path/to/ubuntu-touch-a50-*.zip sh install/a50-install.sh
```

[`scripts/release/test-installer.sh`](../scripts/release/test-installer.sh) runs it with
the tools of a real recovery image against loop devices, no phone needed.

## What it refuses to do

Everything here is checked before the first write:

* **A phone that is not an SM-A505F**, read from the bootloader version. Other A50
  models are untested; extend the check when someone has tried one.
* **A `boot` partition that is not 57,671,680 bytes, or a `system` partition smaller
  than the image.** Sizes are measured on the phone, so storage variants need no
  separate zip.
* **A `vendor` partition that is not Samsung's Android 11.** Another Samsung Android 11
  build only gets a note.
* **A `/data` that will not mount, or still holds Android** - encrypted, or with
  Android's encryption policy still in place. Format Data first.
* **A `/data` with `ubuntu.img` or `rootfs.img`** - a September test build.
* **A damaged zip.** All images are unpacked and hashed once before writing.

Then `system` is written and read back, then `dtb`, and `boot` last. If a read-back does
not match, it says not to reboot and to install again.

## Updating an existing install

You do not need this zip, or a recovery, to take a new kernel. From a running
Ubuntu Touch:

```sh
sudo dd if=boot-a50-<version>.img of=/dev/disk/by-partlabel/boot bs=4M
sync
# read it back BEFORE rebooting
sudo dd if=/dev/disk/by-partlabel/boot bs=512 count=$(( (SIZE + 511) / 512 )) \
    | head -c SIZE | sha256sum
```

Keep the image you are replacing on `/userdata` first. Getting back into TWRP
from a running Linux is unreliable on this device — `Volume Up + Power` from
powered off is the dependable route.
