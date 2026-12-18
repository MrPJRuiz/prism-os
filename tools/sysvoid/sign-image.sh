#!/bin/bash
# Sign the local reset payload outside Docker, then reassemble identical boot partitions.
set -euo pipefail
source tools/sysvoid/signing.sh
iso=$(realpath "${1:?ISO}")
name=$(basename "$iso")
[[ "$name" == sysvoid-*-amd64.iso ]]
mkdir -p out/signed
test ! -e "out/signed/$name"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
xorriso -osirrox on -indev "$iso" -extract /LiveOS/reset.sha256 "$work/reset.sha256"
chmod u+w "$work/reset.sha256"
sign --armor --detach-sign -o "$work/reset.sha256.sig" "$work/reset.sha256"
gpg --verify "$work/reset.sha256.sig" "$work/reset.sha256"
sudo -n docker run --network none --rm -v "$iso:/base.iso:ro" -v "$work:/sig:ro" \
    -v "$PWD/build/iso:/scripts:ro" -v "$PWD/out/signed:/out" wildos-builder bash -ec '
set -o pipefail
tree=/tmp/iso
xorriso -osirrox on -indev /base.iso -extract / "$tree"
cd "$tree"
cmp LiveOS/reset.sha256 /sig/reset.sha256
sha256sum --quiet -c LiveOS/reset.sha256
cp /sig/reset.sha256.sig LiveOS/
efi_img=$tree/boot/grub/efi.img
volid=$(xorriso -indev /base.iso -pvd_info 2>/dev/null | sed -n "s/^Volume Id *: //p")
test -n "$volid"
out=/out/$1
sed -n "/^xorriso -as mkisofs/,$ p" /scripts/make-iso.sh > /tmp/assemble
source /tmp/assemble
checkisomd5 "$out"
cd /out
sha256sum "$1" > "$1.sha256"
' -- "$name"
sign --armor --detach-sign -o "out/signed/$name.sha256.asc" "out/signed/$name.sha256"
