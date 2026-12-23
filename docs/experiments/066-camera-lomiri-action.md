# 066: camera app needs Qt5 `Lomiri.Action` (written up later)

19 October 2026, on the first system-partition install. The preinstalled camera
app 4.1.1 exited with `module "Lomiri.Action" is not installed`: the October
rootfs had only the Qt 6 module, and the earlier phone had the Qt 5 one installed
by hand. Installing the signed `qml-module-lomiri-action` and
`liblomiri-action-qt1` 1.2.2 fixed it; the owner confirmed the camera.

Superseded: the official rootfs of 23 December ships both packages at the same
version, so the A50 no longer carries them.
