#!/bin/bash
# Debian experimental installs vendor PAM files in /etc, where prismos-desktop
# owns the local overrides. Preserve the Debian 13 vendor location instead.
set -euo pipefail
input=$(realpath "${1:?directory of authenticated Debian packages}")
out=$(realpath "${2:?output directory}")
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
(cd "$input" && sha256sum -c - <<'SUMS'
748082f65848582cc9f235e1c678b34f32a17da1e526eceb6fc23f2096c18396  libkscreenlocker6_6.8.4-1_amd64.deb
2b9aa674f7df8cf33bdec8634a882a3953ab877e30c883fbdea274020849b031  kde-config-screenlocker_6.8.4-1_amd64.deb
SUMS
)
for pkg in libkscreenlocker6 kde-config-screenlocker; do
    cd "$tmp"
    dpkg-deb -R "$input/${pkg}_6.8.4-1_amd64.deb" "$pkg"
    cd "$pkg"
    if [[ $pkg == libkscreenlocker6 ]]; then
        mkdir -p usr/lib/pam.d
        for file in kde kde-fingerprint kde-smartcard; do
            mv "etc/pam.d/$file" usr/lib/pam.d/
            sed -i "\|^/etc/pam.d/$file\$|d" DEBIAN/conffiles
        done
        test ! -s DEBIAN/conffiles
        rm DEBIAN/conffiles
        rmdir etc/pam.d etc
    else
        sed -i 's/libkscreenlocker6 (= 6.8.4-1)/libkscreenlocker6 (= 6.8.4-1+prism1)/' DEBIAN/control
        grep -Fq 'libkscreenlocker6 (= 6.8.4-1+prism1)' DEBIAN/control
    fi
    sed -i 's/^Version: 6.8.4-1$/Version: 6.8.4-1+prism1/' DEBIAN/control
    find usr -type f -print0 | LC_ALL=C sort -z | xargs -0 md5sum >DEBIAN/md5sums
    dpkg-deb --root-owner-group -b . "$out/${pkg}_6.8.4-1+prism1_amd64.deb"
done
