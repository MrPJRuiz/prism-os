#!/bin/bash
# Run in a disposable Debian builder with authenticated trixie, sid and
# experimental indexes for amd64 and i386. Never change the target's sources.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
built=$(realpath "${1:?native build directory}")
out=$(realpath -m "${2:?new bundle directory}")
rdp=$(realpath "${3:?patched FreeRDP build directory}")
clients=$(realpath "${4:?native Wayland client build directory}")
qt6=$(realpath "${5:?native keyboard and style directory}")
mkdir "$out"
cd "$out"
mkdir debs updates clients qt6
download() (
    cd "$1"
    mapfile -t packages < <(python3 - "$here/$2" <<'PY'
from pathlib import Path
import sys
from urllib.parse import unquote
for line in Path(sys.argv[1]).read_text().splitlines():
    package, version, arch = unquote(Path(line.split()[1]).stem).split("_")
    print(f"{package}{':i386' if arch == 'i386' else ''}={version}")
PY
)
    apt-get download "${packages[@]}"
)
download debs debian.sha256
download updates lean.sha256
(cd updates && sha256sum --quiet -c "$here/lean.sha256")
for pkg in libfreerdp{,-server,-client}3-3 libwinpr3-3; do
    cp "$rdp/${pkg}_3.34.1+dfsg-2+prismos1_amd64.deb" updates/
done
sha256sum --quiet -c "$here/debian.sha256"
apt-get download libkscreenlocker6=6.8.4-1 kde-config-screenlocker=6.8.4-1
bash "$here/locker.sh" "$PWD" "$PWD/debs"
for name in shell overlays taskmanager notes ui settings desktop welcome branding fonts; do
    files=("$built/prismos-${name}_"*.deb)
    test "${#files[@]}" = 1
    cp "${files[0]}" debs/
done
for name in videos remote rdp; do
    cp "$clients/prismos-${name}_"*+plasma684.1_amd64.deb clients/
done
for name in prismos-desktop prismos-settings plasma-keyboard qt-style-kvantum qt-style-kvantum-themes; do
    files=("$qt6/${name}_"*.deb)
    test "${#files[@]}" = 1
    cp "${files[0]}" qt6/
done
sha256sum debs/*.deb updates/*.deb clients/*.deb qt6/*.deb >SHA256SUMS
