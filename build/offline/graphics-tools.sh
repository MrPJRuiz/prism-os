#!/bin/bash
# Disposable Debian 13 amd64 build environment with signed sid deb-src only.
set -euo pipefail
out=$(realpath "$1")
apt-get source --download-only mokutil=0.7.2-2 sbsigntool=0.9.5-2 efibootmgr=18-4.1
sha256sum -c <<'HASHES'
c65adb354e417741c3c095eb036a0abd974c22aa8798ac0b89b0bcb4b612d1b4  mokutil_0.7.2-2.dsc
afc15a9edb05464fc17b9e9301c48056c277e20921f9fd18ccbc0042bdc446e2  sbsigntool_0.9.5-2.dsc
734e6f3c43bffb3df1026c84ccc85b495d00008b3cef0f39b165070d2f9109af  efibootmgr_18-4.1.dsc
HASHES
for package in mokutil sbsigntool efibootmgr; do
    dpkg-source -x "${package}_"*.dsc "$package"
    (cd "$package" && dpkg-buildpackage -b -us -uc)
    cp "${package}_"*"_amd64.deb" "$out/"
done
