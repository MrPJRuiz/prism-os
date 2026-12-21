#!/bin/bash
# Debian builder mounts the reviewed sources read-only and exports only binaries.
set -euo pipefail
export DEB_BUILD_OPTIONS='parallel=6' LANG=C.UTF-8
out=${1:?output directory}
shift
test "$#" -gt 0
mkdir -p "$out"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
for name in "$@"; do
    [[ $name =~ ^(prismos|prism)-[a-z0-9.-]+$ ]]
    cp -r "/src/packages/$name" .
    (
        cd "$name"
        if [[ $name == prismos-branding ]]; then
            cp -r /src/branding .
            cp -r /src/assets/backgrounds/prism-idle /src/assets/artwork/prism-blue-sky.png /src/boot/prism branding/
        fi
        find . -type f -exec chmod 0644 {} +
        chmod +x debian/rules
        dpkg-buildpackage -b -us -uc
    ) >"$out/$name.log" 2>&1 || { tail -30 "$out/$name.log"; exit 1; }
    debs=("${name}"_*.deb)
    test "${#debs[@]}" = 1
    test "$(dpkg-deb -f "${debs[0]}" Package)" = "$name"
    cp "${debs[0]}" "$out/"
    echo "Built ${debs[0]}"
done
