# Ubuntu Touch for the Samsung Galaxy A50

**SM-A505F · codename `a50` · Exynos 9610 · Ubuntu Touch 26.04 · Halium 11**

A community port. Not endorsed by, affiliated with, or supported by the UBports
Foundation or by Samsung. Built the way UBports community ports are built - a
`deviceinfo`, an `overlay/`, and
[`halium-generic-adaptation-build-tools`](https://gitlab.com/ubports/porting/community-ports/halium-generic-adaptation-build-tools)
- and packaged as a single recovery-flashable zip, because this device has no
fastboot.

> **Development port, not a stable release.** Start at the
> [current handoff](docs/SESSION-HANDOFF-23.md) and the [plan for becoming an
> official UBports port](docs/official-port-plan.md). Published ZIPs predate the
> current system-partition layout and recent fixes.

---

## Specifications

| | |
| ---: | :--- |
| **Model** | Samsung Galaxy A50, SM-A505F (`a50dd`, dual SIM) |
| **SoC** | Samsung Exynos 9610 (`universal9610`), 10 nm |
| **CPU** | Octa-core, 4x Cortex-A73 @ 2.3 GHz + 4x Cortex-A53 @ 1.7 GHz |
| **GPU** | Mali-G72 MP3 |
| **RAM** | 4 GB (`MemTotal: 3651020 kB`) |
| **Storage** | 128 GB UFS (`sda`, 127,943,049,216 bytes) |
| **Display** | 6.4" Super AMOLED, 1080 x 2340, `ro.sf.lcd_density=420` |
| **Battery** | 4000 mAh, non-removable |
| **Kernel** | Linux 4.14.194 |
| **Shipped Android** | 9 (Pie); this port is built against the **Android 11** vendor image |

---

## Firmware

Ubuntu Touch runs against **Samsung's own stock vendor partition** - the
Android 11 `/vendor` provides the audio, camera, GNSS, RIL and sensor HALs that
libhybris loads. The installer deliberately does not touch it. So the phone
must be on stock Android 11 **before** you install, and the port has only been
tested against one build:

| | |
| ---: | :--- |
| Vendor fingerprint | `samsung/a50dd/a50:11/RP1A.200720.012/A505FDDS9CWA2:user/release-keys` |
| Bootloader | `A505FDDS9CVJ1` |

Get there by flashing the stock A505F Android 11 firmware with Odin (Frija,
SamFirm or samfw.com will fetch it) before you start. **Older Android 9 or 10
vendor images are untested and will probably not work** - the HAL interfaces
differ.

Only the `SM-A505F` variant has been tested. Other A50 variants (`A505FN`,
`A505G`, `A505U`, `A505W`) share the SoC and are likely close, but nobody has
tried, and the US carrier variants may not permit an unlocked bootloader at all.

---

## Before you install

> **Not proven from stock yet.** The only test phone came from another ROM. It now runs with Samsung's
> original `vendor`, but its `vbmeta` was changed and it was never reset to stock. The steps below are the planned route, not a tested one:
> [070](docs/experiments/070-install-from-stock.md).

You will lose everything on the phone. Back it up first.

**Coming from LineageOS or another ROM?** Install Samsung's Android 11 with Odin first, as above. Other ROMs
replace the `vendor` partition, which this port needs and does not write; the installer refuses such a phone.

1. **Unlock the bootloader.**
   Settings, About phone, Software information, tap *Build number* seven times;
   then back to Developer options and enable **OEM unlocking**.
   Power off, hold **Volume Up + Volume Down** while plugging in USB to reach
   Download mode, and hold **Volume Up** to confirm the unlock. The phone
   factory-resets itself. Boot Android once more and check that Developer
   options shows **OEM unlocking greyed out and on**; if it does not, the
   unlock did not take and nothing below will work.

2. **Install TWRP.**
   Flash the `.img.tar` as `AP` in Odin, with *Auto Reboot* **off**, **together with a vbmeta image that
   has verification disabled**. Without it the phone does not start
   ([TWRP's page for the A505F](https://twrp.me/samsung/samsunggalaxya505f.html)). Tested here:
   TWRP 3.7.1_12-0 for `a50`, no longer offered there; the 3.7.0 build on that page is untested.
   Then boot straight into recovery - **Volume Up + Power** - the first time.
   Letting stock Android boot once restores the stock recovery, and you have to
   do it again.

3. **Format data.**
   In TWRP: **Wipe, Format Data, type `yes`.**
   This is not the same as "wipe data", and it is not optional. Samsung's
   `/data` is file-based-encrypted; until it is formatted TWRP cannot write to
   it, and the installer will refuse to run.

---

## Install

> **Beta, not published yet.** The zips in Releases are from September 2026, use an
> older layout and were never tested on a phone: do not use them. The current zip is
> built and tested off the phone; it still needs its first install on hardware.

Copy the zip to the phone (SD card, or `adb push` from TWRP), then:

**TWRP, Install, select `ubuntu-touch-a50-*.zip`, swipe.** Then **Reboot, System**. If
TWRP offers to install its app, choose *Do not install*.

The installer checks the phone and the whole download first, then writes three things
and reads them back:

| what | where |
| --- | --- |
| `rootfs.img` - Ubuntu Touch 26.04 + Halium 11 GSI + this port | the `system` partition |
| `dtb.img` - the kernel's device tree | the `dtb` partition |
| `boot.img` - kernel + Halium initramfs | the `boot` partition |

It does **not** touch `vendor`, `efs`, `modem`, `recovery` or the bootloader. TWRP
stays installed and remains the way back.

**Updating:** install the newer zip the same way, *without* formatting. Apps, files and
settings live on `/data`, which the installer does not write to. Changes made to the
system itself (`apt`, edits under `/usr`) are replaced. Settings, Updates does not
offer updates; that needs the [official port](docs/official-port-plan.md).

### 64 GB, 128 GB, 4 GB and 6 GB phones

One zip for all of them. The installer finds partitions by name and measures them, and
only user data should differ with storage size, so there is no size to choose. It stops before
writing if

* the phone is not an `SM-A505F` (it reads the model from the bootloader version)
* the `system` partition is smaller than the image (5300 MiB)
* the `vendor` partition is not Samsung's own Android 11
* `/data` is encrypted, still holds Android, or holds a September test build
* the zip is damaged

Only a 128 GB phone with 4 GB of memory has run this port. Public Android device trees
for the A50 list the same boot, recovery and system sizes; one lists a larger system
partition, which is fine.

First boot takes two to five minutes. If it does not reach the setup wizard,
plug in USB and `telnet 192.168.2.15` - the Halium initramfs runs a debug shell
there when the rootfs will not mount.

### Two builds: pick one

| zip | what it is |
| --- | --- |
| `ubuntu-touch-a50-26.04-1.x-<date>.zip` | the normal one. SSH off, ADB locked, exactly the published Ubuntu Touch rootfs plus this port |
| `ubuntu-touch-a50-26.04-1.x-devel-<date>.zip` | **the debug one.** Same port, but you can get a shell into it before it has finished booting |

**Use the debug build if you are testing the port**, which right now is
everybody — see the warning at the top of the
[release](https://github.com/sadatdaniel/a50-ubuntu-touch/releases). It is the
difference between a bug report that says "it did not boot" and one that has a
journal in it.

The debug build differs in exactly five things, all of them in
[`scripts/release/add-devel-access.sh`](scripts/release/add-devel-access.sh):

* `sshd` is enabled at boot, with password authentication and root login
  allowed (a drop-in over the shipped `PasswordAuthentication no`)
* **root's password is `1234`**
* `usb-tethering.service` is enabled, so USB networking comes up on its own
* `ADBD_SECURE=0` — ADB works without host-key verification
* `/etc/motd` and `/etc/a50-image-variant` say all of this on the device itself

> **It is not a daily driver.** Anyone who can reach the phone over USB can be
> root on it. Do not put a SIM you care about in it, and do not leave it on a
> network you do not control. `passwd root` and
> `rm /etc/ssh/sshd_config.d/99-a50-devel.conf` turn most of it off.

### Getting a shell on the debug build

Plug in USB. The phone brings up an RNDIS interface and answers on
**10.15.19.82** — that is `usb-tethering`'s own default, not a local choice —
so from the PC:

```sh
ssh root@10.15.19.82         # password: 1234
adb shell                    # or this; no key to authorise
```

On Windows, if the interface comes up without an address, give the PC the other
end from an elevated shell:

```
netsh interface ip set address "Ethernet 2" static 10.15.19.100 255.255.255.0
```

(substitute the adapter's real name from `netsh interface show interface`; it
has to be re-added when the phone re-enumerates).

What to collect for a bug report:

```sh
journalctl -b --no-pager                 # everything, this boot
journalctl -b -p warning --no-pager      # just the complaints
systemctl --failed
dmesg | tail -100
lxc-attach -n android -- /system/bin/logcat -d -b all    # Android HAL errors
                                                         # appear NOWHERE else
systemctl status a50-container-prepare.service   # did the port's own setup run?
cat /etc/a50-image-variant
```

`lxc-attach … logcat` is the one people miss. HAL failures do not reach the
journal or `dmesg` at all, and processes outside the container that load
Android libraries through libhybris log there too.

**If it never gets that far** — no `10.15.19.82`, no ADB — the Halium
initramfs runs a telnet debug shell on **192.168.2.15** over USB when the
rootfs will not mount. `telnet 192.168.2.15`, then look at `/proc/last_kmsg`
and whether `/tmpmnt/rootfs.img` is there.

### Going back to Android

TWRP, Wipe, Format Data, then flash stock firmware with Odin as usual. The port
never modifies anything Odin does not overwrite.

---

## What works

Everything below was checked on the device, not inferred. The detail behind
each line is in [`docs/status.md`](docs/status.md) and the numbered experiments
in [`docs/experiments/`](docs/experiments).

- [x] Boots to the Lomiri UI, and survives reboots
- [x] Display, touch, backlight, rotation
- [x] Wi-Fi, including the indicator and hotspot
- [x] **Mobile data** - 2G/3G/4G, registers on LTE, both SIM slots defined
- [x] **Phone calls**
- [x] SMS
- [x] Signal strength indicator (needed an RSRP-appropriate `signalStrengthRange`)
- [x] **Audio** - speaker, ringtone, media, in-call
- [x] **Bluetooth**, including **A2DP** audio to earbuds
- [x] **GPS** - real satellites, a position once a second, from a cold boot
- [x] Location sessions for apps (Pure Maps, uNav)
- [x] **Waydroid** - Android 13 apps, with its own binder domain compiled in
- [x] Sensors: accelerometer, proximity, light
- [x] USB: ADB, charging, MTP file transfer (checked with Windows)
- [x] **Camera** - photos, video recording and playback, since GSI 1585
- [x] **AppArmor** - app confinement enabled
- [x] **Automatic sleep** - 22 and 20 days of uptime in Oct-Dec 2026, about 9% battery a day idle
- [x] SSH (enable it in Settings, About, Developer mode)
- [x] OpenStore, after the 26.04 libxml2 SONAME co-install
- [x] Morph browser, including Google Maps

### Not working

- [ ] **OTA updates.** Four local updates through UBports' own
      `system-image-upgrader` worked and kept user data
      ([065](docs/experiments/065-system-partition-ota.md)). Real updates need
      an `a50` device on `system-image.ubports.com`, which has none yet.
- [ ] Untested: Bluetooth HFP (calls over Bluetooth), wired headphones,
      earpiece routing, VoLTE, NFC.

### Not supported

- **Fingerprint reader.** Closed on 23 December 2026; no further work is planned.
  Use a PIN or passphrase. Findings: [experiment 012](docs/experiments/012-fingerprint.md).

### Waydroid

Waydroid is already in the Ubuntu Touch 26.04 rootfs, so there is nothing to
install. Initialise it once, on Wi-Fi - it downloads about 2 GB:

```sh
sudo waydroid init
```

It picks the right images by itself: LineageOS 20 (Android 13) `VANILLA`, with
the **`HALIUM_11`** vendor image that matches this port's Android 11 vendor
base. Those images land under `/var/lib/waydroid`, which Ubuntu Touch mounts
from userdata, so they do not consume the 6 GB rootfs.

Everything else Waydroid needs on this device is already shipped: the `anbox-*`
binder devices are compiled into the kernel (this 4.14 tree has no binderfs),
a systemd *user* unit starts the session with the right bus, and Waydroid's
crash-looping camera provider is disabled.

Only the `Waydroid` launcher icon is shown, deliberately. In single-window mode
Waydroid exposes a single Android surface, so opening a second app steals the
surface from the first. Start Android apps from inside Android.

---

## Build it yourself

Everything needed is in git and the archived release inputs. The kernel loads
Samsung's firmware from the phone's own `/vendor`, so no blobs are needed.

```sh
git clone https://github.com/sadatdaniel/a50-ubuntu-touch
git clone https://github.com/sadatdaniel/a50-halium
```

### 1. Kernel and device package

UBports' own tools build the kernel, boot image and device package. Use Ubuntu
22.04 with the packages listed in
[conventional-build.yml](.github/workflows/conventional-build.yml), which runs the
same build on GitHub:

```sh
cd a50-ubuntu-touch
./build.sh          # result: out/device_a50.tar.xz
```

It uses the tools' GCC, like UBports' Galaxy S7 port. The `boot.img` inside runs on
the SM-A505F since 23 December 2026. **Do not flash its `recovery.img` yet**: it
lacks the recovery DTBO ([handoff 23](docs/SESSION-HANDOFF-23.md)).
[a50-halium](https://github.com/sadatdaniel/a50-halium) holds the older Proton clang
kernel build.

### 2. The flashable zip

Run `bash scripts/release/fetch-release-inputs.sh` to restore `dl/` (GSI, rootfs and
`dl/validated-packages`) from the archived release, verified against the cohort in
[059](docs/experiments/059-image-package-integration.md). Package installation
requires ARM64 execution, natively or through configured binfmt. Actual fresh
image installation/clean boot remain pending; these are candidate build steps.

```sh
cd a50-ubuntu-touch
# boot.img: partitions/boot.img from out/device_a50.tar.xz of step 1
sudo ./scripts/release/build-device-tarball.sh --boot boot.img
sudo BUILD_NUMBER=5 ./scripts/release/build-rootfs-image.sh  --device-tarball out/device_a50.tar.xz --package-bundle dl/validated-packages
     ./scripts/release/make-installer-zip.sh  --version "$(date -u +%F)"

# ...or the debug build: same thing, plus sshd, a root password, USB
# networking and unlocked ADB
sudo BUILD_NUMBER=5 ./scripts/release/build-rootfs-image.sh  --device-tarball out/device_a50.tar.xz --package-bundle dl/validated-packages --devel
     ./scripts/release/make-installer-zip.sh  --version "$(date -u +%F)" --variant devel
```

Needs root and a loop device, so run it in a container if the host cannot
oblige. The Ubuntu Touch rootfs and the Halium 11 GSI are downloaded from
UBports; nothing proprietary is redistributed.
[`docs/RELEASING.md`](docs/RELEASING.md) has the long version, including the
two places where this port has to deviate from upstream's scripts, and why.

---

## How this repository is organised

| | |
| --- | --- |
| [`deviceinfo`](deviceinfo) | the port's parameters. Every value is marked `[V]` verified, `[C]` convention or `[?]` untested guess, with the evidence in the comment |
| [`overlay/system/`](overlay/system) | the port's userspace, mirroring `/`. Installed into the rootfs by the device tarball |
| [`installer/`](installer) | the recovery-flashable installer |
| [`scripts/release/`](scripts/release) | what builds a release |
| [`docs/UPSTREAMING.md`](docs/UPSTREAMING.md) | how this port would join UBports' update channels, and what it is short of |
| [`gsi.lock`](gsi.lock) | the Halium GSI this port ships, pinned by build number and hash |
| [`docs/UPDATING.md`](docs/UPDATING.md) | how updating works - kernel, rootfs, and why there is no OTA |
| [`docs/status.md`](docs/status.md) | the honest inventory: what is proven, how it was checked, and what is not |
| [`docs/experiments/`](docs/experiments) | one file per investigation - question first, result second, failures included |
| [`REPRODUCE.md`](REPRODUCE.md) | getting from stock to this port's state without this repository's author |

Sibling repositories:

| | |
| --- | --- |
| [a50-halium](https://github.com/sadatdaniel/a50-halium) | the kernel: pinned source, the patch series, the reproducible build |
| [a50-droidian](https://github.com/sadatdaniel/a50-droidian) | a Droidian port of the same device. The **diagnoses** transfer; the Debian packaging does not |

The working rules, which are why the docs read the way they do: search for the
known fix before improvising; read the source that is installed, not upstream
master; "returned 0" is not "worked"; an absent log line is not evidence; one
variable per test; write up failures as carefully as successes.

---

## Licence

GPL-2.0, matching the kernel source and the sibling repositories. No
proprietary vendor blobs are committed or redistributed here.
