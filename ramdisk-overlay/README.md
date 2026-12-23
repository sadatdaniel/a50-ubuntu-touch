# `ramdisk-overlay/`: device fixes for the halium-boot initramfs

`make-bootimage.sh` appends this directory to the upstream halium-boot initramfs
as a second cpio archive. Later entries win, so a file here replaces the upstream
one at the same path. To inspect a built ramdisk, unpack every concatenated
archive: a plain `gzip -dc | cpio -i` stops after the first and shows the
upstream `init`.

`init` is the upstream file with these A50 changes, each found on the device:

1. **`validate_init` is a shell test, not `run-init -n`.** klibc's `run-init`
   opens `/dev/console` even in a dry run. This kernel only has a write-only
   console, so every probe failed and boot panicked.
2. **`init=/sbin/init` is forced.** S-Boot always passes `init=/init`.
3. **`busybox switch_root` does the handoff**, for the same console reason.
4. **`/dev/kmsg` and `/dev/console` are created in the real root first.** Without
   `kmsg` systemd exits with status 1 before the journal exists, and the kernel
   panics after about 36 seconds.

When upstream's `init` changes, rebase these four changes on it and boot-test.
