# Official UBports community-port route

Decided 19 October 2026 (owner). UBports, not us, hosts the A50: GitLab CI in
`ubports/porting/community-ports`, the system-image OTA server, image signing,
downloads, the UBports Installer config and the devices website. No paid
hosting or our own signing keys. Their pipeline builds **the official rootfs
plus our device tarball**, with the kernel built by the standard `build.sh`
(`gsi-port-ci.yml`). Therefore every A50 fix must be upstream or in the device
tarball. The locked package cohort is a bridge, not a release mechanism.

## Gates

1. **Kernel builds and boots with the standard tools** (`build.sh`): **done,
   23 December 2026**, with the tools' GCC 4.9 as the guide and the Galaxy S7 port do.
   Boots, zero failed units, camera, sound, Waydroid and sleep work; GPS fix and
   Bluetooth audio still to confirm. Google clang 11, 12 and 14 hang.
2. **Cohort reduced to zero** (table below).
3. **Device repo in community-ports layout**: `.gitlab-ci.yml` including
   `gsi-port-ci.yml`, `deviceinfo`, `overlay/`, `ramdisk-recovery-overlay/`.
   The repo already has these; the CI include and the tools pin remain.
4. **Unified recovery from the tools** (`deviceinfo_use_unified_recovery`, set);
   builds, but still needs a recovery DTBO (`deviceinfo_dtbo`); not boot-tested.
5. **Installer config** draft: `installer/ubports-a50.yml` passes the official
   schema validator (23 Dec); Heimdall flashing is untested (modelled on the official
   Samsung `herolte.yml`: heimdall BOOT+RECOVERY, recovery, `systemimage:install`).
6. **Contact the UBports porting team** (owner; text ready in
   [porting-team-message.md](porting-team-message.md)) to add `a50` to the
   system-image server and CI; then PRs to `ubports/installer-configs` and the
   devices website.

## Cohort → upstream

Checked 23 December against the official rootfs v532 (`f9c29f23…`).

| Package(s) | State upstream | Action |
|---|---|---|
| lomiri-action-api ×2 | in the rootfs, same version | dropped |
| content-hub ×5 | newer version in the rootfs | dropped |
| lomiri-system-settings ×3 | upstream returned to `RegExpValidator`; fix not needed | dropped |
| libexiv2-27-compat | camera app 4.2.1 links `libexiv2.so.28` | dropped |
| qtmir ×3 (Mir 1) | replaced by `qtmir-qt5-mir2` | dropped; check scaling and Recents on the A50 |
| lomiri ×4 `+a50state.4` | window state merged (MR 331); `closeAllWindows` fix open upstream ([MR 387](https://gitlab.com/ubports/development/core/lomiri/-/merge_requests/387)) | dropped; wait for MR 387 |
| tar `+a50openat2.1` | fix attached to LP #2166326, awaiting sponsorship | keep until released |
| waydroid `+a50singleinstance.2+fdclose.1` | fd leak: PR 2516 open; single instance: draft 6 | keep |

Device-tarball items (overlay, tmpfiles, recovery props, deviceinfo, systempart
in the kernel config) already follow the conventional route.

## Owner actions

- Post upstream reports/MRs (drafts are prepared on request).
- Contact the UBports porting team (forum/Matrix) once gate 1 passes.
