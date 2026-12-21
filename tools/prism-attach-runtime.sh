#!/bin/bash
# Attach private ABI files to the package owning the corresponding Debian app.
set -euo pipefail
dir=${1:?package directory}
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
tar -xf -
for name in prismos-*; do
    test -d "$name/opt"
    deb=("$dir/${name}_"*.deb)
    test "${#deb[@]}" = 1
    dpkg-deb -R "${deb[0]}" "$name-root"
    test "$(dpkg-deb -f "${deb[0]}" Package)" = "$name"
    cp -a "$name/opt" "$name-root/"
    (
        cd "$name-root"
        find opt -type f -print0 | LC_ALL=C sort -z | xargs -0 md5sum >>DEBIAN/md5sums
        sed -i "s/^Installed-Size:.*/Installed-Size: $(du -sk --exclude=DEBIAN . | cut -f1)/" DEBIAN/control
    )
    dpkg-deb --root-owner-group --build "$name-root" "${deb[0]}.new"
    mv "${deb[0]}.new" "${deb[0]}"
done
