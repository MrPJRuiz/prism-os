#!/bin/bash
# Beta boot-only refresh. Keep the signed desktop payloads pinned to 1701.
set -euo pipefail
prev=/out/beta-1701/build
out=/out/beta-1702/build
mkdir -p "$out"
src=/src/packages/prismos-base/files
b=$(mktemp -d)
trap 'rm -rf -- "$b"' EXIT
dpkg-deb -R "$prev"/prismos-base_*+r1701_all.deb "$b"
(cd "$prev"; sha256sum -c "$b/usr/share/prismos/flow3/hashes")
sed -i 's/+r1701$/+r1702/' "$b/DEBIAN/control"
install -m755 "$src/libexec/prism-efi" "$b/usr/libexec/prismos/"
install -m644 "$src/notes.json" "$b/usr/share/prismos/"
(cd "$b"; find usr -type f -print0 | sort -z | xargs -0 md5sum >DEBIAN/md5sums)
dpkg-deb --root-owner-group -b "$b" "$out/prismos-base_0.1.42+prism2+r1702_all.deb"
