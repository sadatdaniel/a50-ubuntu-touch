# Ubuntu Touch for the Samsung Galaxy A50 (`a50`, SM-A505F)

Halium 11 port of Ubuntu Touch 26.04 for the Exynos 9610 Galaxy A50. The layout follows the UBports community
ports: a [`deviceinfo`](deviceinfo), an [`overlay/`](overlay) and
[halium-generic-adaptation-build-tools](https://gitlab.com/ubports/porting/community-ports/halium-generic-adaptation-build-tools).

This is an unofficial port by one person, not made or supported by the UBports Foundation or Samsung. **It is
developed with the help of AI (Claude)** and tested by hand on one phone.

> **Beta:** [beta 7, 29 December 2026](https://github.com/sadatdaniel/a50-ubuntu-touch/releases/tag/26.04-1.x-2026-12-29-beta7).
> The install steps below are **not tested straight from Samsung's firmware yet**: the test phone came from a LineageOS generic
> system image ([070](docs/experiments/070-install-from-stock.md)). Do not use the zips from September 2026: they are an older
> layout and were never tested on a phone.

| Home | Launcher | Apps | OpenStore |
|---|---|---|---|
| <img src="docs/screenshots/home.png" width="190" alt="Home screen with clock and circle"> | <img src="docs/screenshots/launcher.png" width="190" alt="Launcher on the left edge"> | <img src="docs/screenshots/apps.png" width="190" alt="App list with Waydroid"> | <img src="docs/screenshots/openstore.png" width="190" alt="OpenStore start page"> |

## Device

| | |
|---|---|
| Codename | `a50` (`a50dd`) |
| Model | SM-A505F only. A505FN, A505G, A505U and the others are untested, and the installer refuses them |
| SoC | Samsung Exynos 9610, ARM64 |
| Memory / storage | tested with 4 GB / 128 GB; the same zip should fit the other sizes |
| Kernel | Linux 4.14.194 |
| Halium base | 11, on Samsung's own Android 11 `vendor` (tested: `A505FDDS9CWA2`) |
| Partitions | A-only, separate `system`, `vendor` and `dtb`; no fastboot |

## Status

| Feature | State |
|---|---|
| Start, display, touch, Restart, Power off | works |
| Wi-Fi | works; uses more battery while it is on and no known network is near |
| Mobile data, hotspot | works; hotspot only while not connected to a Wi-Fi network |
| Calls, SMS | works; calls last checked on beta 6 |
| Sound: speaker, microphone | works |
| Camera: photo, video | works; sound in videos is dull (a limit of Ubuntu Touch's camera, all devices) |
| Sleep, alarm from sleep | works |
| Waydroid (Android apps) | works; stayed on its loading screen once, `waydroid session stop` and opening it again helped |
| GPS, Bluetooth music, file transfer over USB | worked on earlier builds, not checked again on this beta |
| Charging | works; the time until fully charged is wrong |
| Bluetooth calls, wired headphones, VoLTE, NFC | untested |
| Updates from Settings | not available: needs an official UBports port. Install a newer zip instead |
| Fingerprint reader | not supported, not planned |

Details and evidence: [docs/status.md](docs/status.md), [docs/experiments/](docs/experiments).

## Install

**This erases the phone, and unlocking permanently trips Samsung's Knox.** You do this at your own risk. Back up first and charge the phone.

You need a computer with `adb` and these files:

- [samloader](https://github.com/topjohnwu/samloader-rs/releases/latest), the tool LineageOS uses for Samsung phones
- `twrp-3.7.0_11-0-a505f.img` from [TWRP](https://twrp.me/samsung/samsunggalaxya505f.html)
- `vbmeta.img` and `ubuntu-touch-a50-*.zip` from [Releases](https://github.com/sadatdaniel/a50-ubuntu-touch/releases)

### 1. Samsung's Android 11

Check it in Settings, About phone, Software information. **Coming from LineageOS or another ROM, always install Samsung's
firmware first:** other ROMs replace `vendor`, which this port needs and does not write.

**Exception:** a generic system image (GSI, for example LineageOS) on Samsung's own Android 11 `vendor`, with TWRP already
working. The test phone started like this: go straight to step 4. The installer refuses any other `vendor` before it writes.

```sh
samloader download --model SM-A505F --region YOUR_REGION     # for example INS
samloader flash --BL BL_*.tar.md5 --AP AP_*.tar.md5 --CP CP_*.tar.md5 --CSC CSC_*.tar.md5
```

For this and the next steps the phone must be in Download mode: power it off, hold **Volume Up + Volume Down** and
connect it to the computer, then press **Volume Up** to continue.

### 2. Unlock the bootloader

1. Connect to Wi-Fi. In Settings, About phone, Software information, tap *Build number* seven times.
2. In Developer options, switch on **OEM unlocking**.
3. Go to Download mode, but hold **Volume Up** at the warning and confirm. The phone erases itself.
4. Go through Android's setup, connect to Wi-Fi, open Developer options again and check that **OEM unlocking** is still on.

### 3. TWRP

`vbmeta.img` switches off Android's boot check. Without it the phone does not start with TWRP. In Download mode:

```sh
samloader flash --partition VBMETA vbmeta.img --partition RECOVERY twrp-3.7.0_11-0-a505f.img --no-reboot
```

Then hold **Volume Down + Power** until the screen goes off, and straight away **Volume Up + Power** until TWRP shows. If
Android starts instead, it removes TWRP and you have to repeat this step.

### 4. Ubuntu Touch

1. In TWRP: **Wipe, Format Data**, type `yes`. This is required: Samsung encrypts `/data`.
2. **Reboot, Recovery**, then copy the zip: `adb push ubuntu-touch-a50-VERSION.zip /sdcard/`
3. **Install**, choose the zip, swipe. It checks the phone and the zip before it writes `system`, `dtb` and `boot`, and
   reads each one back.
4. **Reboot, System**. If TWRP offers its app, choose *Do not install*. The first start takes two to five minutes.

## Update

Install the newer zip with TWRP in the same way, **without** formatting. Apps, files and settings stay. Changes to the
system itself (`apt`, files under `/usr`) are replaced.

## Back to Android

Install Samsung's firmware as in step 1. This erases the phone.

## Waydroid

Open the Terminal on Wi-Fi and run `sudo waydroid init` once; it downloads about 1 GB. Only the Waydroid icon is shown:
start Android apps from inside it.

## Build

On Ubuntu 22.04 with the packages listed in [conventional-build.yml](.github/workflows/conventional-build.yml):

```sh
./build.sh                                        # kernel, boot image and device package: out/device_a50.tar.xz
bash scripts/release/fetch-release-inputs.sh      # the exact Ubuntu Touch and Halium files of the release
```

[docs/RELEASING.md](docs/RELEASING.md) explains how these become the zip, [the debug build](docs/debug-build.md) and how
each is checked. `scripts/release/build-vbmeta.sh` makes `vbmeta.img`. **Do not flash the `recovery.img` from `out/` yet**
([handoff 23](docs/SESSION-HANDOFF-23.md)). Nothing of Samsung's is in this repository or in the zip.

## Report a bug

Search the [issues](https://github.com/sadatdaniel/a50-ubuntu-touch/issues) first, then open one with the zip's version,
what you did and what happened. `journalctl -b --no-pager` in the Terminal gives the log; remove phone numbers and
names before posting it. Please do not report problems of this port to UBports.

## More

- [Current state and next steps](docs/SESSION-HANDOFF-23.md), [plan for an official port](docs/official-port-plan.md)
- [How updates work](docs/UPDATING.md), [Halium image used](gsi.lock)
- Kernel: [android_kernel_samsung_exynos9610_mint](https://github.com/sadatdaniel/android_kernel_samsung_exynos9610_mint)

## Credits

[UBports](https://ubports.com) and [Halium](https://halium.org), the Mint kernel for the Exynos 9610, the UBports Galaxy S7, S10 and
Z Fold3 ports, [LineageOS](https://lineageos.org), [Waydroid](https://waydro.id) and [TWRP](https://twrp.me).

## License

[GPL-2.0](LICENSE), like the kernel.
