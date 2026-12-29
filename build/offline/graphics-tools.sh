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
# Debian currently supplies 0.7.2 packaging. Use it with the pinned
# upstream 0.7.3 release until a newer Debian source is available.
commit=9ddb02fd2e3f5a2cc4dc3b4eacfe2f099916f548
curl -fsSL "https://codeload.github.com/lcp/mokutil/tar.gz/$commit" -o mokutil.tar.gz
echo "27cc748ebb54e3a12795c96cdd797d434bfbb8e71c363e70fb81fb431c4820a8  mokutil.tar.gz" | sha256sum -c -
dpkg-source -x mokutil_0.7.2-2.dsc orig
mkdir mokutil
tar -xf mokutil.tar.gz --strip-components=1 -C mokutil
cp -a orig/debian mokutil/
{
    cat <<'CHANGE'
mokutil (0.7.3-1~prism1) trixie; urgency=medium

  * Build upstream 0.7.3 for Prism OS Beta.

 -- Prism OS Developers <updates@sysvoid.com>  Tue, 22 Dec 2026 17:30:00 +0000

CHANGE
    cat orig/debian/changelog
} >mokutil/debian/changelog
(cd mokutil && dpkg-buildpackage -b -us -uc)
cp mokutil_0.7.3-1~prism1_amd64.deb "$out/"
# Preserve the locked distro tool. Build a separate maintenance client for
# firmware where only the signed shim boot snapshot exposes SecureBoot.
mkdir maintenance
tar -xf mokutil.tar.gz --strip-components=1 -C maintenance
patch -d maintenance -p1 --fuzz=0 < "$(dirname "$(realpath "$0")")/mokutil-shim-status.patch"
(cd maintenance && autoreconf -fi && ./configure --disable-bash-completion && make -j4)
install -s -m755 maintenance/src/mokutil "$out/mokutil-shim"
for package in sbsigntool efibootmgr; do
    dpkg-source -x "${package}_"*.dsc "$package"
    (cd "$package" && dpkg-buildpackage -b -us -uc)
    cp "${package}_"*"_amd64.deb" "$out/"
done
