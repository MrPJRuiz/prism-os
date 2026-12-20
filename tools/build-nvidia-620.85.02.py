#!/usr/bin/env python3
"""Build local Debian 13 updates for the Prism 620.70.10 open driver.

Run unprivileged in a fresh directory on the target amd64 machine with
its original NVIDIA .debs in /var/cache/apt/archives and current APT lists.
Output is for local installation only. No driver is installed by this tool.
"""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

OLD = '620.70.10'
NEW = '620.85.02'
REV = NEW + '-0prism1'
CACHE = Path('/var/cache/apt/archives')


def run(*args):
    subprocess.run(args, check=True)


def digest(path, algorithm='sha256'):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, algorithm).hexdigest()


def fetch(name, url, expected):
    path = Path(name)
    if not path.exists():
        run('curl', '-fSL', '--retry', '3', url, '-o', path)
    if digest(path) != expected:
        raise ValueError(f'Checksum mismatch: {path}')


def inputs():
    fetch('driver.run', f'https://download.nvidia.com/XFree86/Linux-x86_64/{NEW}/NVIDIA-Linux-x86_64-{NEW}.run',
          '7e4d8a1e690ca3d4b9bd5650d19450b864ef970eb4d0a8b3a74dfcb84395e534')
    fetch('open.tar.gz', f'https://codeload.github.com/NVIDIA/open-gpu-kernel-modules/tar.gz/refs/tags/{NEW}',
          'afdbd06c129d83834caee49d9764ac8fe0afb2dd07e6030db776ef18befaad58')
    fetch('settings.tar.bz2', f'https://download.nvidia.com/XFree86/nvidia-settings/nvidia-settings-{NEW}.tar.bz2',
          'fa7b6105a5b807253adb64c3d4e016c49f8976a4af53e0533e7206566d39cd63')
    run('sh', 'driver.run', '--extract-only', '--target', 'release')
    run('tar', 'xf', 'settings.tar.bz2')
    # The standalone installer embeds NV-CONTROL. Debian also ships a shared library.
    headers = Path('build-headers')
    headers.mkdir()
    subprocess.run(['apt', 'download', 'libx11-dev', 'libxext-dev', 'x11proto-dev',
                    'libxau-dev', 'libxcb1-dev', 'libxdmcp-dev'], cwd=headers, check=True)
    for deb in headers.glob('*.deb'):
        run('dpkg-deb', '-x', deb, headers)
    run('gcc', '-shared', '-fPIC', '-O2', '-Ibuild-headers/usr/include',
        '-Wl,-soname,libXNVCtrl.so.0', '-o', 'release/libXNVCtrl.so.0.0.0',
        f'nvidia-settings-{NEW}/src/libXNVCtrl/NVCtrl.c', '-l:libXext.so.6', '-l:libX11.so.6')


def templates():
    rows = subprocess.check_output(['dpkg-query', '-W', '-f=${Package} ${Architecture} ${Version} ${db:Status-Status}\n'], text=True)
    packages = []
    for row in rows.splitlines():
        if len(row.split()) != 4:
            continue
        name, arch, version, state = row.split()
        if version != OLD + '-1' or state != 'installed':
            continue
        deb = CACHE / f'{name}_{version}_{arch}.deb'
        info = subprocess.check_output(['apt-cache', 'show', f'{name}:{arch}={version}'], text=True)
        if f'SHA256: {digest(deb)}' not in info.splitlines() or 'developer.download.nvidia.com' not in subprocess.check_output(
                ['apt-cache', 'policy', f'{name}:{arch}'], text=True):
            raise ValueError(f'Unverified package template: {deb}')
        packages.append(deb)
    if len(packages) != 59:
        raise ValueError('Expected the complete Prism 620.70.10 amd64 + i386 package set')
    return packages


def replace_text(path):
    data = path.read_bytes()
    if OLD.encode() in data:
        if b'\0' in data:
            raise ValueError(f'Unmatched binary: {path}')
        path.write_bytes(data.replace((OLD + '-1').encode(), REV.encode()).replace(OLD.encode(), NEW.encode()))


def header(path):
    with path.open('rb') as stream:
        return stream.read(5)


def rebuild(deb, root):
    name, _, arch = deb.stem.split('_')
    run('dpkg-deb', '-R', deb, root)
    if name == 'nvidia-kernel-open-dkms':
        src = root / 'usr/src' / ('nvidia-' + OLD)
        conf = (src / 'dkms.conf').read_bytes()
        shutil.rmtree(src)
        src.mkdir()
        run('tar', 'xf', 'open.tar.gz', '--strip-components=1', '-C', src)
        (src / 'dkms.conf').write_bytes(conf)
        replace_text(src / 'dkms.conf')
    for path in sorted(root.rglob('*'), reverse=True):
        rel = path.relative_to(root).as_posix()
        if path.is_symlink():
            target = os.readlink(path)
            if OLD in target:
                path.unlink()
                path.symlink_to(target.replace(OLD, NEW))
        elif path.is_file() and not rel.startswith(('usr/src/', 'usr/share/doc/')):
            filename = path.name.replace(OLD, NEW)
            base = Path('release/32' if arch == 'i386' else 'release')
            source = base / filename
            if filename.endswith('.bin') and 'firmware/' in rel:
                source = base / 'firmware' / filename
            if filename == 'nvngx_dlssd.dll':
                source = base / 'ngx-builtins' / filename
            # Preserve Debian integration files and maintainer scripts.
            if source.is_file() and not rel.startswith(('DEBIAN/', 'etc/', 'usr/lib/systemd/', 'usr/share/applications/')):
                if header(path)[:4] == b'\x7fELF' and header(source) != header(path):
                    raise ValueError(f'ELF class mismatch: {path}')
                shutil.copyfile(source, path)
            else:
                if header(path)[:4] == b'\x7fELF' or filename.endswith(('.bin', '.dll', '.exe')):
                    raise ValueError(f'Missing release file: {filename}')
                replace_text(path)
        if OLD in path.name:
            path.rename(path.with_name(path.name.replace(OLD, NEW)))
    with (root / 'DEBIAN/md5sums').open('w') as sums:
        for path in sorted(root.rglob('*')):
            rel = path.relative_to(root).as_posix()
            if path.is_file() and not path.is_symlink() and not rel.startswith(('DEBIAN/', 'etc/')):
                print(digest(path, 'md5'), rel, sep='  ', file=sums)
    run('dpkg-deb', '--root-owner-group', '-Zzstd', '-z2', '-b', root, f'debs/{name}_{REV}_{arch}.deb')


if __name__ == '__main__':
    if os.getuid() == 0:
        raise SystemExit('Build as an unprivileged user')
    os.umask(0o022)
    packages = templates()
    inputs()
    Path('debs').mkdir()
    for package in packages:
        with tempfile.TemporaryDirectory(dir='.') as tmp:
            rebuild(package, Path(tmp) / 'pkg')
