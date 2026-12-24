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

**Conventional option, not tested.** The device tree property
`arm,no-tick-in-suspend` (`Documentation/devicetree/bindings/arm/arch_timer.txt`,
used by many mainline SoCs) makes the kernel use the RTC instead. The RTC counts whole
seconds, so small steps can remain, but the error should no longer add up. No report
for this SoC was found in a web search.

**Pass criteria.** After at least 50 wakes, `CLOCK_BOOTTIME` agrees with the corrected
wall clock within 2 s, and sleep, wake and alarms still work.
