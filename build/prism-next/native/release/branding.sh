#!/bin/bash
# Patch only launcher resources in the validated native branding package.
set -euo pipefail
echo "16fc54e7bfce21ae3a49844eb878e3da77a61f3ee9c477d8900c627c233ee6ed  $1" | sha256sum -c -
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
dpkg-deb -R "$1" "$tmp"
sed -i 's/^Version: 0.1.279+plasma684.1$/Version: 0.1.279+plasma684.2/' "$tmp/DEBIAN/control"
for path in applications/org.sysvoid.PrismSteam.desktop plasma/plasmoids/org.prismos.start/contents/ui/StartButton.qml; do
    file="$tmp/usr/share/$path"
    sed -i 's/applications-games/steam/g' "$file"
    grep -q steam "$file"
done
(cd "$tmp"; xargs -d '\n' md5sum < <(cut -c35- DEBIAN/md5sums) >DEBIAN/new; mv DEBIAN/new DEBIAN/md5sums)
dpkg-deb --root-owner-group -Zzstd -z3 -b "$tmp" "$2"
