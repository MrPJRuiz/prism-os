#!/bin/bash
# Add the final layers to an existing native test bundle. Pass trusted build dirs.
set -euo pipefail
export LC_ALL=C
here=$(dirname "$(realpath "$0")")
base=$(realpath "${1:?native bundle}")
out=$base/refresh
shift
test -f "$base/SHA256SUMS"
mkdir "$out"
for stage in . graphics office; do
    dir=$out/$stage
    mkdir -p "$dir/local"
    if [[ $stage != office ]]; then
        mkdir "$dir/pool"
        (
            cd "$dir/pool"
            if [[ -n ${PRISM_ARCHIVE_CACHE:-} ]]; then
                while read -r digest file; do
                    cp "$PRISM_ARCHIVE_CACHE/$stage/$file" .
                done <"$here/$stage/archives.sha256"
            else
                python3 - "$here/$stage/archives.sha256" <<'PY' | xargs -r apt-get download
from pathlib import Path
import sys
from urllib.parse import unquote
for line in Path(sys.argv[1]).read_text().splitlines():
    name, version, arch = unquote(Path(line.split()[1]).stem).split("_")
    print(f"{name}{':i386' if arch == 'i386' else ''}={version}")
PY
            fi
            cd ..
            sha256sum --quiet -c "$here/$stage/archives.sha256"
        )
    fi
    while read -r file; do
        for path in "$@"; do
            if [[ -f "$path/${file##*/}" ]]; then
                test ! -e "$dir/$file"
                cp "$path/${file##*/}" "$dir/$file"
            fi
        done
        test -s "$dir/$file" || { echo "Missing $file" >&2; exit 1; }
    done <"$here/$stage/local.list"
    (cd "$dir"; sha256sum local/*.deb >local.sha256)
done
mkdir "$out/clients"
client=prismos-rdp_0.1.51+plasma684.2_amd64.deb
for path in "$@"; do
    if [[ -f "$path/$client" ]]; then
        test ! -e "$out/clients/$client"
        cp "$path/$client" "$out/clients/"
    fi
done
cd "$out"
test -s "clients/$client"
sha256sum pool/*.deb local/*.deb graphics/{pool,local}/*.deb office/local/*.deb clients/*.deb \
    local.sha256 {graphics,office}/local.sha256 >SHA256SUMS
