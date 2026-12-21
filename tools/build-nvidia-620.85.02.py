#!/usr/bin/env python3
"""Build local Debian 13 updates for the Prism 620.70.10 open driver.

Run unprivileged in a fresh directory on the target amd64 machine with
its original NVIDIA .debs in /var/cache/apt/archives and current APT lists.
Output is for local installation only. No driver is installed by this tool.
"""
import hashlib
import os
from pathlib import Path
import runpy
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


if __name__ == '__main__':
    if os.getuid() == 0:
        raise SystemExit('Build as an unprivileged user')
    os.umask(0o022)
    helper = Path(__file__).resolve().parents[1] / 'packages/prismos-settings/data/nvidia_channel.py'
    rebuild = runpy.run_path(str(helper))['rebuild']
    packages = templates()
    inputs()
    Path('debs').mkdir()
    for package in packages:
        with tempfile.TemporaryDirectory(dir='.') as tmp:
            rebuild(package, Path(tmp) / 'pkg', NEW, REV)
