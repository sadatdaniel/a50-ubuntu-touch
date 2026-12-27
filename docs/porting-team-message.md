# Message to the UBports porting team

Post it in the [Porting category of the UBports forum](https://forums.ubports.com/category/33/porting)
or in the Telegram group `@ubports_porting` (both named in the porting guide). Only the
owner posts it. Check the "tested" lines against the current state first.

**Do not paste this (27 December 2026).** It was written with AI, and the UBports forum
deletes such posts. Use it only as a fact sheet; see
[the AI policy note](official-port-plan.md#on-hold-ubports-ai-policy-checked-27-december-2026).

---

**Title:** [Port] Samsung Galaxy A50 (SM-A505F), 26.04, Halium 11 GSI: boots with the standard tools, looking for the next steps

Hi everyone,

I have been porting Ubuntu Touch 26.04 to the Samsung Galaxy A50 (SM-A505F, Exynos
9610, Halium 11 GSI) and would like to make it an official community port.

**Where it stands (23 December 2026)**

- `build.sh` with halium-generic-adaptation-build-tools builds the kernel, boot image
  and device tarball. The kernel is built with the tools' GCC, like the Galaxy S7 port,
  and runs on my phone.
- The phone runs the official 26.04-1.x daily rootfs of 23 December (Lomiri on Mir 2) from
  the system partition, installed with `system-image-upgrader`. Four local updates kept my
  user data.
- Tested on this build: display and touch, Wi-Fi, sound, camera photos and video, Waydroid,
  MTP and suspend.
- Tested on earlier builds, still to repeat on this one: calls, SMS, mobile data, GPS and
  Bluetooth audio.
- Not tested: VoLTE, NFC, wired headphones, calls over Bluetooth. The fingerprint reader is
  not supported.

**Still open**

- The recovery image from the tools is not boot-tested. The A50 uses boot header version 1,
  and `make-bootimage.sh` seems to drop the recovery DTBO for that version. I can send a merge
  request.
- I still carry two packages on top of the official rootfs: `tar` (openat2 on kernel 4.14,
  LP #2166326) and `waydroid` (single instance and a file descriptor leak, upstream PR 2516).
- I have a draft installer config that passes your schema check. Flashing with Heimdall is
  untested.

**My questions**

1. What do you need from me to host the device repository and kernel under
   `ubports/porting/community-ports`, and to add `a50` to CI and the system-image server?
2. Can the two packages be handled in the official rootfs, or how do other 4.14 ports deal
   with them?
3. Is there a preferred way to ship a recovery DTBO with several board revisions (`custom0`
   and `custom1`)?
4. Would someone with another A50 like to test? One other owner has already built it.

**Links**

- Port: https://github.com/sadatdaniel/a50-ubuntu-touch
- Kernel: https://github.com/sadatdaniel/android_kernel_samsung_exynos9610_mint, branch `halium-a50-ut-llvm`
- Build with the standard tools: https://github.com/sadatdaniel/a50-ubuntu-touch/actions/runs/51397591435
- Bugs I found on the way, with proposed fixes: https://github.com/sadatdaniel/a50-ubuntu-touch/blob/main/docs/upstream-drafts.md

I used an AI assistant (Claude Code) for much of the work and tested the results on my own
phone. I am happy to change whatever does not fit your conventions.

Thanks!
