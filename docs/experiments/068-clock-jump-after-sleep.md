# 068: the clock jumps ahead after every sleep (24 to 26 December 2026)

**Symptom.** The journal kept only a few hours. journald starts a new file whenever the
wall clock moves backwards and stops at its default limit of 100 files. That happened at
almost every wake: 92 of 92 file changes, by 0.50 to 0.71 s (median 0.57 s), whatever the
sleep length. `CLOCK_BOOTTIME` gained 387 s on the corrected clock in 13 h.

## Cause (proven on the phone, 26 December)

1. Every 11 minutes `CONFIG_RTC_SYSTOHC` writes the NTP time to the RTC. Linux 4.14
   always writes the next second 0.5 s early, as PC RTCs expect. The A50's S2MPU09 starts
   the second at the write. Measured: RTC 0.34 s ahead before a write, 0.49 s after it
   (0.5 s minus about 12 ms for the write).
2. At resume `rtc_resume()` sets the system clock back to the RTC (`old_delta` stays 0
   for errors under 2 s), so the error returns after every wake.
3. `systemd-timesyncd` steps the clock back, and the cycle repeats.

Without a network the error stays below a second; it does not add up as first assumed.
`CLOCK_BOOTTIME` does add up, because it counts every repeat as sleep.

## Fix: upstream

Linux 4.15 fixed this in `0f295b0650c9` ("rtc: Allow rtc drivers to specify the tv_nsec
value for ntp"). It applies to our tree with small context changes. As that commit asks,
the RTC driver then sets its own value: `set_offset_nsec = 0` for the S2MPU09.
Kernel branch `halium-a50-ut-rtc-sync` (`468616f1`, `c0f34d8e`), CI run 51926270028.
Image `boot-rtc-sync.img` `c8693ff4…`
(53825536 bytes): same config, ramdisk files and load addresses as the GCC kernel; only
`rtc_*` interfaces changed, and no loadable modules are in use.
Installed on 26 December; results below.

**Pass criteria.** After an NTP sync the RTC is within 50 ms of the system clock; after at
least 50 wakes `CLOCK_BOOTTIME` agrees with the wall clock within 5 s; the journal keeps
more than a day; sleep, wake and alarms still work.

## Result so far: first check passes, sleep not tested yet

`boot-rtc-sync.img` installed 26 December about 14:11 with the owner's OK; read back
correctly, vendor, recovery and `dtb` unchanged. No failed units; touch, sound and Wi-Fi
work. The RTC was 1.65 s ahead of the system clock before the time sync and
**0.006 s behind it after the sync** (two readings, 15 s apart). The old kernels left it
0.49 s ahead after each write. The phone then left USB, so a later 11-minute write was
not seen.

Baseline for the sleep test: `CLOCK_BOOTTIME` 27 s at 14:11:54 on the unsynced clock,
so good to about 2 s. The old kernels gained about 21 s per hour, mostly asleep.

## First attempt, wrong: `arm,no-tick-in-suspend`

The first theory blamed the ARM timer. A DTS change could not work: the A50 loads
Samsung's DTB from the `dtb` partition and the boot image has none. A kernel switch with
the same effect (branch `halium-a50-ut-rtc-sleep`, `02b94cb8`, run 51534711236,
`771f90df…`) was installed on 24 December with the owner's OK. It boots and runs well but
changed nothing: +1054 s in 49 h. The kernel log shows the RTC was already in use at
resume. To be replaced; do not merge.

## Commands, in recovery after `mount /data`

```sh
N=/data/user-data/phablet/a50-next K=/data/a50-kernel-test
# install the upstream fix over the first attempt:
sh $K/flash-boot-image.sh $N/boot-rtc-sync.img c8693ff470f8ae984dfe298231864107a52530919e753033b8e2faaccff5f5e9 771f90dff7d27999d294093cdd56253ad548e3d46d0d914cdf6c3e5b0852e11c 53825536
# from the upstream fix back to the GCC kernel:
sh $K/flash-boot-image.sh $N/boot-conv-gcc.img 47e5fe5a10b5b8d023a18edd0d44d3456a84e720df6d8f257285bf51fe2dc72b c8693ff470f8ae984dfe298231864107a52530919e753033b8e2faaccff5f5e9 53825536
# from the first attempt back to the GCC kernel:
sh $K/flash-boot-image.sh $N/boot-conv-gcc.img 47e5fe5a10b5b8d023a18edd0d44d3456a84e720df6d8f257285bf51fe2dc72b 771f90dff7d27999d294093cdd56253ad548e3d46d0d914cdf6c3e5b0852e11c 53825536
```

`boot-conv-gcc.img` is also in release `inputs-20261223`.
