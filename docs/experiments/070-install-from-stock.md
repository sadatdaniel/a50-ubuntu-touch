# 070 — Installing from Samsung's firmware or another ROM

27 December 2026. Question from the owner: how do other people get from stock Android, or from
another ROM, to this port? **Answer so far: not proven. Every test ran on one phone whose
`vendor`, `dtb` and `vbmeta` partitions were not Samsung's originals.** Nothing was changed on the phone.

## How the test phone differs from a stock phone

In August it ran a LineageOS 22.1 GSI on Samsung's vendor `A505FDDS9CWA2`, with TWRP, multidisabler 3.1
and the MintBeta-1413 AOSP kernel zip. Our installer never writes these partitions, so the changes stayed.

| Partition | On the test phone | Stock | Checked by |
|---|---|---|---|
| `vbmeta` | flags 3, checks off (a patched file lies next to TWRP in the owner's Odin folder) | checks on | saved image of August |
| `dtb` | Mint's, 134329 bytes identical to the file in its zip (its script runs `flash_generic dtb`) | Samsung's | image read on 27 August; no later write known |
| `vendor` | `vaultkeeper` and `proca` services commented out, `proca` and `wsm` removed from the manifest, `fileencryption=ice` replaced, a zram fstab added | all present | file dates, and a comparison with the owner's stock CWA2 `vendor.img` |

So [068](068-clock-jump-after-sleep.md) and the README were wrong to call `dtb` and `vendor` Samsung's originals.

What each means for a stock phone:

- **Encryption entry: no problem expected.** Halium's `mount_all` patch
  ([0002](https://github.com/Halium/hybris-patches/blob/halium-11.0/system/core/0002-halium-init-modify-mount_all-to-skip-mounts-and-trig.patch))
  skips the mounts and always reports "not encrypted". `/data` still has to be formatted.
- **zram fstab: no problem expected.** Ubuntu Touch has its own `zram-swap`.
- **`vaultkeeper`, `proca`: unknown.** `cass` and `emservice`, two services of the same kind, did hang the container.
- **`dtb`: unknown, highest risk.** Our Mint-based kernel has never started with Samsung's DTB.

## What the conventions say

- **LineageOS wiki** ([Galaxy S10](https://wiki.lineageos.org/devices/beyond1lte/install/)): install the required stock
  version first, also when coming from another custom ROM; unlock; recovery from Download mode; format data; install.
  Some Samsung guides also flash a `vbmeta.img` ([A52](https://wiki.lineageos.org/devices/a52q/install/)).
- **TWRP** ([A505F](https://twrp.me/samsung/samsunggalaxya505f.html)): without a vbmeta image with verity disabled,
  TWRP leaves the phone unable to start. Use the `.tar` with Odin.
- **UBports Samsung ports** replace vendor files with bind mounts from `halium-overlay/vendor/`. The Galaxy Z Fold3 port
  has `cass.rc` and `vaultkeeperd` there; the S10 port asks for a given vendor image.
- XDA refuses automated reading, so the A50 threads are unread.

**TWRP:** the tested build `twrp-3.7.1_12-0-a50.img.tar`
(`d4e9abd7bf7a0e9a4ccaeee66f21d3cef311490a56ef33347adf9d21cf9f1869`) is no longer on twrp.me; the
official page now offers `twrp-3.7.0_11-0-a505f`, not tested with our zip.

## Route for the guide

One route for everybody, because it gives a known start: Samsung's Android 11 with Odin, unlock, TWRP with
vbmeta, Format Data, our zip. Other ROMs may replace `vendor`, `dtb` or `dtbo`; stock puts them back.

## Next

1. Build: put the DTB of our own kernel tree in the zip and write it to `dtb`; check first how official
   ports and the recovery handle that partition, so OTA does the same.
2. Build: disable `vaultkeeper` and `proca` the way the official ports do.
3. Installer: refuse a vendor that is not Samsung's (`ro.vendor.build.fingerprint`), and point to the stock step.
4. vbmeta: find a file users may download that is not Samsung firmware (`avbtool`, as LineageOS does).
5. **Test on the phone, owner present and with their OK:** real stock firmware with Odin, then the guide word for word.
   This erases the phone and replaces the test phone's changed partitions.

Until step 5 passes, the zip must not be published as installable from stock.
