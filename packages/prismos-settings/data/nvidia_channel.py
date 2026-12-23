#!/usr/bin/python3
"""Prepare Prism's reviewed NVIDIA builds for APT without running nvidia-installer."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

OLD = '620.70.10'
CACHE = Path('/var/cache/apt/archives')
HERE = Path(__file__).resolve().parent
REPO = 'https://developer.download.nvidia.com/compute/cuda/repos/debian13/x86_64/'
RELEASES = {
    'latest': ('620.85.02', 'https://download.nvidia.com/XFree86/Linux-x86_64/620.85.02',
               '7e4d8a1e690ca3d4b9bd5650d19450b864ef970eb4d0a8b3a74dfcb84395e534',
               'afdbd06c129d83834caee49d9764ac8fe0afb2dd07e6030db776ef18befaad58'),
    'beta': ('621.73.07', 'https://developer.nvidia.com/downloads/assets/gameworks/downloads/secure/Vulkan_Beta_Drivers',
             'd51890451e954f4a7ce987514357883de31684f77fd93601fb3fb436171121b0',
             '652d44ce6d0f1bbd5e51e87ee0f2106ef2995d1dfb0c3302d63c40fd5d503384'),
}


def run(*args):
    subprocess.run(args, check=True)


def digest(path, algorithm='sha256'):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, algorithm).hexdigest()


def fetch(name, url, expected):
    path = Path(name)
    local = Path('/usr/share/prism-offline/nvidia') / path.name
    if not path.exists() and local.is_file() and digest(local) == expected:
        shutil.copyfile(local, path)
    if not path.exists():
        run('curl', '-fsSL', '--proto', '=https', '--max-time', '900', '--retry', '3', url, '-o', path)
    if digest(path) != expected:
        raise ValueError(f'Checksum mismatch: {path}')



def replace_text(path, NEW, REV):
    data = path.read_bytes()
    if OLD.encode() in data:
        if b'\0' in data:
            raise ValueError(f'Unmatched binary: {path}')
        path.write_bytes(data.replace((OLD + '-1').encode(), REV.encode()).replace(OLD.encode(), NEW.encode()))


def header(path):
    with path.open('rb') as stream:
        return stream.read(5)


def rebuild(deb, root, NEW, REV):
    name, _, arch = deb.stem.split('_')
    run('dpkg-deb', '-R', deb, root)
    if name == 'nvidia-kernel-open-dkms':
        src = root / 'usr/src' / ('nvidia-' + OLD)
        conf = (src / 'dkms.conf').read_bytes()
        shutil.rmtree(src)
        src.mkdir()
        run('tar', 'xf', 'open.tar.gz', '--strip-components=1', '-C', src)
        (src / 'dkms.conf').write_bytes(conf)
        replace_text(src / 'dkms.conf', NEW, REV)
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
                replace_text(path, NEW, REV)
        if OLD in path.name:
            path.rename(path.with_name(path.name.replace(OLD, NEW)))
    if name == 'nvidia-settings' and not Path('release/libXNVCtrl.so.0.0.0').exists():
        # The .run settings build embeds NV-CONTROL. Keep Debian's standalone
        # library available to other clients without coupling it to this beta.
        control = root / 'DEBIAN/control'
        control.write_text(control.read_text().replace(f'libxnvctrl0 (= {REV}), ', ''))
    with (root / 'DEBIAN/md5sums').open('w') as sums:
        for path in sorted(root.rglob('*')):
            rel = path.relative_to(root).as_posix()
            if path.is_file() and not path.is_symlink() and not rel.startswith(('DEBIAN/', 'etc/')):
                print(digest(path, 'md5'), rel, sep='  ', file=sums)
    run('dpkg-deb', '--root-owner-group', '-Zzstd', '-z2', '-b', root, f'debs/{name}_{REV}_{arch}.deb')



def check_cards(manifest):
    supported = json.loads(manifest.read_text())
    ids = {int(c['devid'], 16) for c in supported['chips'] if 'legacybranch' not in c}
    for dev in Path('/sys/bus/pci/devices').glob('*'):
        if (dev / 'vendor').read_text().strip() == '0x10de' and (dev / 'class').read_text().startswith('0x03'):
            if int((dev / 'device').read_text(), 16) not in ids:
                raise ValueError('Selected release does not support every NVIDIA display adapter')


def prepare(channel):
    version, base, driver_hash, source_hash = RELEASES[channel]
    os.umask(0o022)
    fetch('driver.run', f'{base}/NVIDIA-Linux-x86_64-{version}.run', driver_hash)
    fetch('open.tar.gz', f'https://codeload.github.com/NVIDIA/open-gpu-kernel-modules/tar.gz/refs/tags/{version}', source_hash)
    run('sh', 'driver.run', '--extract-only', '--target', 'release')
    check_cards(Path('release/supported-gpus/supported-gpus.json'))
    multiarch = 'i386' in subprocess.check_output(['dpkg', '--print-foreign-architectures'], text=True).split()
    Path('debs').mkdir()
    for line in (HERE / 'nvidia-templates.sha256').read_text().splitlines():
        expected, name = line.split()
        if name.startswith('libxnvctrl0_') or (name.endswith('_i386.deb') and not multiarch):
            continue
        deb = CACHE / name
        if not deb.exists() or digest(deb) != expected:
            fetch(name, REPO + name, expected)
            deb = Path(name)
        with tempfile.TemporaryDirectory(dir='.') as tmp:
            rebuild(deb, Path(tmp) / 'pkg', version, version + '-0prism1')


if __name__ == '__main__':
    action, channel = sys.argv[1:]
    if action == 'version':
        print(RELEASES[channel][0])
    elif action == 'check-offline' and channel == 'latest':
        check_cards(Path('/usr/share/prism-offline/supported-gpus.json'))
    elif action == 'prepare':
        try:
            prepare(channel)
        except (OSError, ValueError, subprocess.CalledProcessError) as error:
            sys.exit(f'E: NVIDIA {channel} preparation failed: {error}')
    else:
        sys.exit(2)
