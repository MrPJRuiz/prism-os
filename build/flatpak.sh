#!/bin/bash
# Run in an empty directory in the trixie builder, with security sources.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
version=$(apt-cache policy flatpak | awk '/Candidate:/ {print $2}')
test -n "$version" && test "$version" != "(none)"
apt-get build-dep -y -P nocheck,nodoc,noinsttest --only-source "flatpak=$version"
apt-get source --only-source "flatpak=$version"
cd flatpak-*/
cp "$SRC"/build/patches/flatpak/10-rename.patch debian/patches/
echo 10-rename.patch >>debian/patches/series
{
    printf 'flatpak (%s+prismos1) trixie; urgency=medium\n\n  * Retry extension resolution during concurrent renames.\n\n -- Prism OS Developers <updates@sysvoid.com>  %s\n\n' "$version" "$(date -R)"
    cat debian/changelog
} >debian/changelog.new
mv debian/changelog.new debian/changelog
DEB_BUILD_PROFILES="nocheck nodoc noinsttest" DEB_BUILD_OPTIONS="nocheck nodoc parallel=${BUILD_THREADS:-4}" dpkg-buildpackage -us -uc -b
