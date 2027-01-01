# 071: wrong charging time, and frequent wakes without Wi-Fi (1 January 2027)

## Charging time: known fix, built, not on the phone yet

**Cause** (found on 29 December, [070](070-install-from-stock.md)): the kernel reports the battery current in mA; `Documentation/power/power_supply_class.txt`
and UPower expect µA.

**Known solution:** the kernel for the sister chip Exynos 9611, which has the same Samsung battery driver, fixed it on 21 August 2026
([d938e726f116](https://github.com/Exynos9611Development/android_kernel_samsung_universal9611/commit/d938e726f116fd1e024ae2541c60c1db09a8ee29)): both values
times 1000, only where they are handed to programs. Another Samsung kernel with this driver does the same. One went back to mA in 2025, because some
Android apps expect it; that does not matter for UPower. 070 said there was no ready-made fix, because only UBports' own ports were searched.

Our branch `halium-a50-ut-current-ua`, commit `5a86a3dc`, on top of the phone's kernel (`c0f34d8e`).

- **Charging itself does not change:** the charging code uses its own variables and asks the fuel gauge directly, still in mA. All drivers were
  searched: nothing in the kernel reads these two values from the battery entry.
- **Not checked:** whether Samsung's battery service in the Android container expects mA.

**Simulated with UPower 1.91.1** (umockdev, 4000 mAh, 1 A, 60 %, correct answer 1.6 hours):

| Kernel reports | Time to full |
|---|---|
| 1000 (now) | none at first, then 9.8 minutes after one percent more |
| 1000000 (fix) | 1.6 hours from the start, unchanged after one percent more |

`charge_now` is wrong as well (Samsung returns its charging mode there), but UPower gave the same answer with 1, with a real value and without the file.

**Build:** CI run [53086521645](https://github.com/sadatdaniel/a50-ubuntu-touch/actions/runs/53086521645). Image `boot-current-ua.img`
`e2e05e4bf12ca0c0bf33318079480ba19917c097df8dbb6536f94bdc822f807b` (53825536 bytes, `partitions/boot.img` in `device_a50.tar.xz`). Compared with the phone's
`boot-rtc-sync.img`: same configuration (5931 lines), same 357 ramdisk files, same load addresses and command line; only the kernel code differs.

**Installing and the way back**, in recovery after `mount /data`, owner present and with their OK:

```sh
N=/data/user-data/phablet/a50-next K=/data/a50-kernel-test
OLD=c8693ff470f8ae984dfe298231864107a52530919e753033b8e2faaccff5f5e9 NEW=e2e05e4bf12ca0c0bf33318079480ba19917c097df8dbb6536f94bdc822f807b
sh $K/flash-boot-image.sh $N/boot-current-ua.img $NEW $OLD 53825536
sh $K/flash-boot-image.sh $N/boot-rtc-sync.img $OLD $NEW 53825536     # back
```

**Pass criteria on the phone:** `current_now` in µA; time to full steady and within about a quarter of the real time between 50 and 80 %;
charging speed, sleep, sound and Wi-Fi as before.

## Frequent wakes: the test, ready to run

With Wi-Fi on but no known network, and mobile data on, beta 7 woke about every 10 s (070). `scripts/experiments/wake-log.sh` records the cause the
kernel gives for every wake, without root and without changing anything. Tested with a made-up kernel log only, not on the phone yet.

1. Phone on the cable: copy the script to `~/a50-next`, `sh wake-log.sh start`.
2. Unplug, hotspot off, screen off, 15 minutes each: **A** Wi-Fi off, mobile data on. **B** Wi-Fi on but not connected, mobile data off.
3. Cable back: `sh wake-log.sh report FROM TO` for each part, then `sh wake-log.sh stop`.

Many wakes only in A point to mobile data, only in B to the Wi-Fi search; the cause lines should name the chip.
