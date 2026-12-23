#!/bin/bash
# Run in /delivery on the verified image builder after packages.py.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
old=old/usr/share/prismos-native
mkdir -p pool
for type in full native; do
    file=prismos-flow3-${type}_1.0+r1693_amd64.deb
    pkg=$type/pkg
    data=$pkg/usr/share/prismos-flow3
    mkdir -p "$pkg/DEBIAN" "$data"
    cp -al "$type/debs" "$data/"
    if [[ $type == full ]]; then cp "$old/remove" "$data/"; else : >"$data/remove"; fi
    echo dracut-live >>"$data/remove"
    cp "$old"/*.py "$data/"
    for f in runtime-check.sh retire-drkonqi-links.sh transaction.sh; do
        sed -e "s/grep -Fxq 'Suites: beta'/grep -Exq 'Suites: (stable|beta)'/" \
            -e 's@/var/lib/prismos-native@/var/lib/prismos-flow3@g' \
            -e 's/Before native Plasma Beta/Before Prism Flow 3/' \
            "$old/$f" >"$data/$f"
    done
    python3 "$here/transaction.py" "$data/transaction.sh" "$type"
    (cd "$data"; sha256sum debs/* remove *.py *.sh >SHA256SUMS)
    cat >"$pkg/DEBIAN/control" <<CONTROL
Package: prismos-flow3-$type
Version: 1.0+r1693
Architecture: amd64
Maintainer: Prism OS Developers <updates@sysvoid.com>
Section: admin
Priority: optional
Conflicts: prismos-flow3-$([[ $type == full ]] && echo native || echo full)
Installed-Size: $(du -sk "$pkg/usr"|cut -f1)
Description: Offline desktop files for Prism Flow 3 ($type)
 Downloaded and reviewed by Prism OS before the offline update.
CONTROL
    dpkg-deb --root-owner-group -Znone -b "$pkg" "pool/$file"
done
(cd pool; sha256sum *.deb >../hashes)
