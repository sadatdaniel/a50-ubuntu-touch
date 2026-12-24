# 068: the clock jumps ahead after every sleep (24 December 2026)

**Symptom.** The journal kept only about 2.5 hours. journald started a new file at
almost every wake and stopped at its default limit of 100 files.

**Cause.** journald rotates when the wall clock moves backwards. After each wake the
clock is ahead, then `systemd-timesyncd` sets it back.

| Check (GCC kernel, OTA 4, 13 h since boot) | Result |
|---|---|
| File changes where the wall clock went back | 92 of 92; monotonic clock 0 of 92 |
| Correction per wake | median 0.57 s, range 0.50 to 0.71 s |
| Depends on sleep length (0-5 s to over 120 s) | barely: 0.56 to 0.62 s |
| `CLOCK_BOOTTIME` gained on the corrected wall clock | 387 s |

Without a network nothing corrects it, so the clock would run fast.

**Where.** `timekeeping_resume()` takes the sleep time from `arch_sys_counter`, which
the kernel treats as reliable in suspend (`CLOCK_SOURCE_SUSPEND_NONSTOP`). The exact
hardware reason is not known. Not known either: whether the Proton kernel did the
same; its logs are gone.

**Documented fix.** The device tree property `arm,no-tick-in-suspend`
(`Documentation/devicetree/bindings/arm/arch_timer.txt`) makes the kernel use the RTC
instead. Many mainline SoCs use it, and so does a Galaxy Note 8 port for the related
Exynos 8895 (nhansp/android_kernel_samsung_universal8895-devicetrees, d90329fecc).

**Why it needs a kernel change here (custom).** The A50 loads its DTB from the separate
`dtb` partition, which holds Samsung's file; the boot image contains no DTB. A first
build that only changed the DTS (run 51532316722) could not work and was deleted. We do
not write `dtb`: recovery most likely uses it too, so a bad file could leave only
download mode. Kernel branch `halium-a50-ut-rtc-sleep` (02b94cb8) sets the same switch
in `arm_arch_timer.c` for `samsung,exynos9610`. Remove it once the port ships its own
DTB with the property.

The RTC counts whole seconds, so small steps can remain, but the error should no longer
add up. **Installed on 24 December; the sleep test is still open.**

**Pass criteria.** After at least 50 wakes, `CLOCK_BOOTTIME` agrees with the corrected
wall clock within 2 s, and sleep, wake and alarms still work.

## Test image (24 December: installed 08:46, boots; sleep test pending)

CI run 51534711236, `boot-rtc-sleep.img` `771f90df…` (53825536 bytes). Compared with the
running GCC kernel: same config, `Module.symvers`, load addresses and ramdisk files; the
`samsung,exynos9610` check is present. Running kernel backed up as `boot-conv-gcc.img` in
release `inputs-20261223`. In recovery, after `mount /data`:

```sh
N=/data/user-data/phablet/a50-next K=/data/a50-kernel-test
NEW=771f90dff7d27999d294093cdd56253ad548e3d46d0d914cdf6c3e5b0852e11c
OLD=47e5fe5a10b5b8d023a18edd0d44d3456a84e720df6d8f257285bf51fe2dc72b
sh $K/flash-boot-image.sh $N/boot-rtc-sleep.img $NEW $OLD 53825536
# back:
sh $K/flash-boot-image.sh $N/boot-conv-gcc.img $OLD $NEW 53825536
```
