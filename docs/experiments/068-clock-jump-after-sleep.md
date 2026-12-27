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

## Result after a night (27 December): much better, 5 s limit missed

`boot-rtc-sync.img` installed 26 December about 14:11 with the owner's OK; read back
correctly, vendor, recovery and `dtb` unchanged. Read 27 December 07:59, after 17.8 h,
743 sleeps, 95 % of the time asleep. No failed units, no crash files.

| Check | Old kernels | Now | Verdict |
|---|---|---|---|
| `CLOCK_BOOTTIME` against the wall clock | about +21 s per hour | +17.4 s in 17.8 h (1 s per hour) | **missed** (limit 5 s) |
| Clock set back | at almost every wake | at least 18 times in 743 sleeps, 0.4 to 1.3 s | better |
| New journal files | 100 in a few hours | 21 in 17.8 h, so about 3 days kept | pass |
| RTC against system clock | +0.49 s after each write | -0.006 s after the first sync, -0.03 to -0.20 s this morning | first sync passes |
| Sleep and wake | works | works | pass |
| Alarm | | not tested on this kernel | open |

**What is left is not the RTC.** Over 61 s it ran +23 ppm against the raw timer. The
system clock is what moves: it ran +501 ppm, and 2 minutes later timesyncd's correction
stood at -500 ppm, the opposite kernel limit. NTP replies over Wi-Fi with power saving
took 130 to 310 ms with 80 to 130 ms of jitter, a likely reason for the swing (not proven).

From the code: 4.14 rewrites the RTC only after 659 s of *awake* time, about every 4 h
overnight, with whatever error the system clock has then. Resume copies that error back,
which fits the steps coming in groups.

**Possible next step, not built or tested:** Linux 5.11 `c9e6189fb031` ("ntp: Make the
RTC synchronization more reliable") times the write with a wall-clock timer, so it would
follow the first NTP sync after a sleep. `35b603f8a78b` does not apply (only jumps of 1 s
or more). Low priority: the visible time is right to under a second.

## First attempt, wrong: `arm,no-tick-in-suspend`

The first theory blamed the ARM timer. A DTS change could not work: the A50 loads
the DTB from the `dtb` partition (on this phone Mint's, see [070](070-install-from-stock.md)) and the boot image has none. A kernel switch with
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
