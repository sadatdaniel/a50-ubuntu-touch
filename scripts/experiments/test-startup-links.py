#!/usr/bin/env python3
"""Check a release device tarball (or the committed overlay): startup links,
file modes, and nothing in paths an OTA cannot update."""
import io
from pathlib import Path, PurePosixPath
import subprocess
import sys
import tarfile

if len(sys.argv) > 1:
    archive = tarfile.open(sys.argv[1])
else:
    repo = Path(__file__).resolve().parents[2]
    archive = tarfile.open(fileobj=io.BytesIO(subprocess.check_output(
        ['git', '-c', 'tar.umask=0022', 'archive', 'HEAD', 'overlay/system'], cwd=repo)))
with archive:
    members = {m.name.rstrip('/'): m for m in archive.getmembers()}
    entries = [m for m in members.values() if '.wants/' in m.name and not m.isdir()]
    assert entries, 'No startup dependencies found'
    for m in entries:
        assert m.issym(), f'{m.name}: expected symlink, got ordinary file'
        # A relative link resolves from its containing directory.
        if PurePosixPath(m.name).name.startswith('a50-'):
            target = PurePosixPath(m.name).parent / m.linkname
            parts = []
            for part in target.parts:
                if part == '..':
                    parts.pop()
                elif part != '.':
                    parts.append(part)
            assert '/'.join(parts) in members, f'{m.name}: missing target {m.linkname}'
    assert any(m.name.endswith('/repowerd.service.wants/a50-enable-autosuspend.service')
               for m in entries), 'Missing automatic suspend startup dependency'
    for m in members.values():
        # The initramfs copies /etc/systemd to userdata once and never again.
        assert '/etc/systemd/' not in m.name, f'{m.name}: an OTA can never update this; use usr/lib/systemd'
        # logrotate, among others, ignores configuration writable by group.
        assert m.issym() or not m.mode & 0o022, f'{m.name}: group/world writable ({m.mode:o})'
    configs = [m for m in members.values() if m.name.endswith(
        '/usr/lib/systemd/user/pulseaudio.service.d/zz-a50-hybris.conf')]
    assert len(configs) == 1, 'Missing first-boot audio namespace configuration'
    with archive.extractfile(configs[0]) as config:
        assert b'UnsetEnvironment=HYBRIS_USE_VENDOR_NAMESPACE' in config.read()
    print(f'PASS: {len(entries)} startup links, file modes and first-boot audio configuration')
