#!/bin/bash
# Run in a disposable sid build root with deb-src enabled and devscripts installed.
set -euo pipefail
repo=$(realpath "$(dirname "$0")/../../..")
version=3.34.1+dfsg-2
mkdir "${1:?new build directory}"
cd "$1"
apt-get --no-install-recommends -y build-dep "freerdp3=$version"
apt-get source --download-only "freerdp3=$version"
sha256sum -c - <<'SUMS'
7e69f99b79a377bac6cb42f5aac5eed565175492477e56ba7eeb66fd5ee2a410  freerdp3_3.34.1+dfsg-2.dsc
a49427dd6bca637d9a4616c07101f751b9ce08257c9d21865f64b15ac8e50caa  freerdp3_3.34.1+dfsg.orig.tar.xz
a2e7ead60653f18a3169a512779f6ea040e156c84354d050ff40279053d78ca8  freerdp3_3.34.1+dfsg-2.debian.tar.xz
SUMS
dpkg-source -x "freerdp3_$version.dsc"
cd freerdp3-*/
for patch in "$repo"/build/patches/freerdp3/*.patch; do
    cp "$patch" debian/patches/
    basename "$patch" >>debian/patches/series
done
dpkg-source --before-build .
grep -qx '20-drive-linux-files-hidden.patch' .pc/applied-patches
DEBFULLNAME='Prism OS Developers' DEBEMAIL=updates@sysvoid.com dch --newversion "$version+prismos1" -D experimental 'Rebuild with Prism shared-drive rules against the native media stack.'
DEB_BUILD_OPTIONS="nocheck nodoc parallel=${JOBS:-8}" dpkg-buildpackage -us -uc -b
