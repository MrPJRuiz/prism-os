#!/bin/bash
set -euo pipefail
here=$(dirname "$(realpath "$0")")
out=/out/beta-1699/build
mkdir -p "$out"
b=$(mktemp -d)
trap 'rm -rf -- "$b"' EXIT
dpkg-deb -R /out/beta-1691/build/prismos-base_*1691_all.deb "$b"
sed -i 's/+r1691$/+r1699/' "$b/DEBIAN/control"
cp /src/packages/prismos-base/files/notes.json "$b/usr/share/prismos/"
helpers=/src/packages/prismos-base/files/libexec
install -Dm755 "$helpers"/prism-mok-{retire,review} -t "$b/usr/libexec/prismos"
install -Dm644 "$helpers/prism-mok-review.desktop" "$b/etc/xdg/autostart/prism-mok-review.desktop"
echo /etc/xdg/autostart/prism-mok-review.desktop >>"$b/DEBIAN/conffiles"
install -m755 /src/packages/prismos-base/files/grub/10_prismos "$b/usr/lib/prismos/grub.d/"
install -Dm644 hashes "$b/usr/share/prismos/flow3/hashes"
install -Dm755 "$here/flow3" "$b/usr/libexec/prismos/flow3"
install -Dm755 "$here/review" "$b/usr/libexec/prismos/flow3-review"
unit=$b/usr/lib/systemd/system
mkdir -p "$unit/system-update.target.wants"
sed 's/prismos-native-upgrade/prismos-flow3/g;s@/usr/bin/prismos-flow3@/usr/libexec/prismos/flow3@g;s/prismos-native/prismos-flow3/g;s/Beta desktop migration/Flow 3 update/' "$here/../release/prismos-native-upgrade.service" >"$unit/prismos-flow3.service"
ln -s ../prismos-flow3.service "$unit/system-update.target.wants/"
app=org.sysvoid.PrismFlow3.desktop
mkdir -p "$b/usr/share/applications"
cat >"$b/usr/share/applications/$app" <<ENTRY
[Desktop Entry]
Type=Application
Name=Prism OS Update
Icon=system-software-update
Exec=/usr/libexec/prismos/flow3-review
Categories=System;
ENTRY
cp "$b/usr/share/applications/$app" "$b/etc/xdg/autostart/"
echo "/etc/xdg/autostart/$app" >>"$b/DEBIAN/conffiles"
(cd "$b"; find usr -type f -print0 | sort -z | xargs -0 md5sum >DEBIAN/md5sums)
dpkg-deb --root-owner-group -b "$b" "$out/prismos-base_0.1.42+prism2+r1699_all.deb"

# Publish the exact installer input without replacing a running machine's
# locally signed kernel, module tree or enrollment via an APT upgrade.
kernel=/out/beta-1698/linux.deb
echo "758a5156707ab8004b4a4138fa94d3531dfcc515ac2ac55af6fbcd220f55d8cd  $kernel" | sha256sum -c -
payload="$b/payload"
mkdir -p "$payload/DEBIAN"
install -Dm644 "$kernel" "$payload/usr/share/prismos/kernel-payload/7.4.0-4/linux.deb"
cat >"$payload/DEBIAN/control" <<'CONTROL'
Package: prismos-kernel-payload
Version: 7.4.0-4
Architecture: amd64
Maintainer: Prism OS Developers <updates@sysvoid.com>
Section: admin
Priority: optional
Description: Prism 7.4 installer input built with GCC 16.2
 Stages the kernel archive for installation media. Does not activate a
 kernel, enroll keys or change boot settings on the current machine.
CONTROL
dpkg-deb --root-owner-group -Znone -b "$payload" "$out/prismos-kernel-payload_7.4.0-4_amd64.deb"
