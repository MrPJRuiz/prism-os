#!/bin/bash
# Build the patched style and manager in a disposable sid build root.
set -euo pipefail
patches=$(realpath "$(dirname "$0")/../../patches/kvantum")
mkdir "${1:?new build directory}"
cd "$1"
apt-get source --download-only kvantum=1.1.9-1
sha256sum -c - <<'HASH'
c3fcd25353b1b8efd1fc5a67ae2f3b2ccf9b99393be921fb54f629b141e6d72d  kvantum_1.1.9-1.debian.tar.xz
5155bb2da9d86294b07f860f2edcebc8cd5dc008d405251288762f136de505d3  kvantum_1.1.9-1.dsc
a9ca7d108b73e932227c10e435dc6c46b53306d752a8720f91813039770513df  kvantum_1.1.9.orig.tar.xz
cc32dab98abf4cb07ba6a48be171b1e4ed8f00343a4fc5d4415567bee8baaf5f  kvantum_1.1.9.orig.tar.xz.asc
HASH
dpkg-source -x kvantum_1.1.9-1.dsc
cd kvantum-1.1.9
sed -i '/libqt5.*-dev,/d' debian/control
sed -i '/dh_auto_configure --builddirectory=qt5build/,/^execute_before_dh_auto_build:/c\
\nexecute_before_dh_auto_build:' debian/rules
sed -i '\|/qt5/plugins|d' debian/qt-style-kvantum.install
for patch in "$patches"/*.patch; do
    patch -p1 --batch --fuzz=0 --no-backup-if-mismatch <"$patch"
done
sed -i '1s/1.1.9-1)/1.1.9-1+prismos1)/' debian/changelog
dpkg-buildpackage -b -us -uc -J"${JOBS:-8}"
