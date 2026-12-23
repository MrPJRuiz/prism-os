#!/bin/bash
# Only the loose QML and its package metadata change in this native build.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
base=$(realpath "${1:?native prismos-shell archive}")
out=$(realpath "${2:?output directory}")
[[ $(dpkg-deb -f "$base" Package) == prismos-shell ]]
version=$(dpkg-deb -f "$base" Version)
[[ $version == *+plasma684.1 ]]
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
dpkg-deb -R "$base" "$tmp"
cd "$tmp"
patch --batch -p1 --fuzz=0 --no-backup-if-mismatch <"$here/effects.patch"
grep -q 'qml6-module-qt5compat-graphicaleffects' DEBIAN/control
sed -i 's/qml6-module-qt5compat-graphicaleffects/qml6-module-qtquick-effects (>= 6.9)/;s/^Version:.*/Version: '"$version"'+effects1/' DEBIAN/control
# Recompute all existing checksums, retaining the package's conffile policy.
cut -c35- DEBIAN/md5sums | tr '\n' '\0' | xargs -0 md5sum >"$tmp/new-sums"
mv new-sums DEBIAN/md5sums
md5sum --quiet -c DEBIAN/md5sums
dpkg-deb --root-owner-group --build . "$out/"
