# Rule book

Rules for anyone, human or AI, working on this port. They always apply. If one
blocks the work, stop and ask the owner.

## 1. Conventions first (highest priority)

Before writing any fix, check in this order and say what you found:

1. **Official docs:** <https://docs.ubports.com>, source at
   <https://gitlab.com/ubports/docs/docs.ubports.com>; for the kernel or
   userspace, the upstream project's own docs.
2. **Official ports:** how `gitlab.com/ubports/porting/community-ports` solve it.
   Closest to the A50: Samsung Galaxy S7 (`samsung-exynos8890`) and the Android 11
   ports.
3. **Known solutions:** UBports issue trackers, forum, Launchpad, upstream commits.

Then take the first that works:

- a setting or method the docs describe
- what official ports already do
- a fix sent upstream; general bugs belong there, not in this repo
- a custom fix, only when the first three fail. Label it as custom, record why the
  others do not work and when it can be removed, and get the owner's OK before
  installing it.

The overlay is for A50-specific files. Do not use it to patch general bugs in
shared components such as Lomiri.

## 2. The phone

- Flash or change the phone only with the owner present and after their OK.
- Check phone health and the backup first; know the way back before writing.
- Keep the Samsung vendor partition untouched.
- Never enter the owner's passwords; root steps on the running system are theirs.

## 3. Privacy and publishing

- Nothing from the device goes into the repo or commit messages: no numbers,
  serials, addresses, contacts, screenshots or raw logs.
- Never publish Samsung firmware or a recovery that skips signature checks.
- Posting on trackers, forums or merge requests needs the owner's OK each time.

## 4. Work

- Target: official UBports community port, Ubuntu Touch 26.04
  ([plan](docs/official-port-plan.md)). Fingerprint support is closed.
- Builds must be reproducible from GitHub: pinned inputs, hashes, small scripts.
- Record evidence and rollback steps; never call something tested when it was not.
- Keep the `out-aa*` folders in `a50-halium` and other projects' Docker data.
- No paid compute and no large local builds without the owner's OK.
- Current state: the newest `docs/SESSION-HANDOFF-*.md`.
