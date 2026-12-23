#!/bin/bash
# Run in a disposable Debian builder with authenticated trixie, sid and
# experimental indexes for amd64 and i386. Never change the target's sources.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
built=$(realpath "${1:?native build directory}")
out=$(realpath -m "${2:?new bundle directory}")
mkdir "$out"
cd "$out"
mkdir debs
mapfile -t packages < <(python3 - "$here/debian.sha256" <<'PY'
from pathlib import Path
import sys
from urllib.parse import unquote
for line in Path(sys.argv[1]).read_text().splitlines():
    package, version, arch = unquote(Path(line.split()[1]).stem).split("_")
    print(f"{package}{':i386' if arch == 'i386' else ''}={version}")
PY
)
(
    cd debs
    apt-get download "${packages[@]}"
)
sha256sum --quiet -c "$here/debian.sha256"
apt-get download libkscreenlocker6=6.8.4-1 kde-config-screenlocker=6.8.4-1
bash "$here/locker.sh" "$PWD" "$PWD/debs"
for name in shell overlays taskmanager notes ui settings desktop welcome branding fonts; do
    files=("$built/prismos-${name}_"*.deb)
    test "${#files[@]}" = 1
    cp "${files[0]}" debs/
done
sha256sum debs/*.deb >SHA256SUMS
