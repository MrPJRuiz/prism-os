#!/bin/bash
# Run with the native 6.8.4 build dependencies in a disposable build root.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
repo=$(realpath "$here/../../..")
dest=$(realpath -m "${1:?new package directory}")
mkdir "$dest"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
apt-get source --download-only plasma-keyboard=6.8.4-1
sha256sum -c - <<'HASH'
7df2ae9c014bd5c737350aaede311d89ee7c3b3ab1e19cedece7c5b1ac88a20f  plasma-keyboard_6.8.4-1.debian.tar.xz
51f5ea389254f3466742be1c9080cfd45f93dcd5af047ba27c9bee2319cea3fe  plasma-keyboard_6.8.4-1.dsc
8f18f37ea125fc27e0bf5db7f7c8cc05f936a50de184b5297eabbe52a5bd966e  plasma-keyboard_6.8.4.orig.tar.xz
54071f41f2b8896604dbef31ef408c3001e3e0cf46dbb5b288a89472c54d6459  plasma-keyboard_6.8.4.orig.tar.xz.asc
HASH
dpkg-source -x plasma-keyboard_6.8.4-1.dsc
(
    cd plasma-keyboard-6.8.4
    patch --batch -p1 --fuzz=0 <"$here/plasma-layout.patch"
    sed -i '1s/6.8.4-1)/6.8.4-1+prismos1)/' debian/changelog
    dpkg-buildpackage -b -us -uc -J"${JOBS:-8}"
    # Debian allows failures in override_dh_auto_test. Require the compositor test.
    xvfb-run -a ctest --test-dir "obj-$(dpkg-architecture -qDEB_HOST_GNU_TYPE)" --no-tests=error --output-on-failure
)
cp -r "$repo"/packages/prismos-{desktop,settings} .
find prismos-* -type f -exec chmod 0644 {} +
chmod 755 prismos-*/debian/rules
git apply "$here/keyboard.patch"
sed -i '\| opt/prism68/|d' prismos-desktop/debian/links
for name in desktop settings; do
    (
        cd "prismos-$name"
        sed -i '1s/)/+plasma684.2)/' debian/changelog
        QT_QPA_PLATFORM=offscreen dpkg-buildpackage -b -us -uc -J"${JOBS:-8}"
    )
done
cp plasma-keyboard_*.deb prismos-{desktop,settings}_*.deb "$dest/"
