#!/bin/bash
# Run inside the disposable Linux build environment after building GRUB.
set -euo pipefail
src=$(cd "$(dirname "$0")" && pwd)
dvd=$(realpath "${1:?Extracted Debian DVD directory}")
art=$(realpath "${2:?Generated theme art directory}")
output=$(realpath -m "${3:?New ISO path}")
grub=${GRUB_PREFIX:-/usr/local}
[[ ! -e $output && -f $dvd/.disk/info && -d $art/icons ]]
grep -aq prism_tiles "$grub/lib/grub/x86_64-efi/gfxmenu.mod"
grep -aq prism_tiles "$grub/lib/grub/x86_64-efi/normal.mod"
"$grub/bin/grub-script-check" "$src/grub.cfg"
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
cd "$stage"
for item in "$dvd"/* "$dvd"/.disk; do
  case ${item##*/} in boot|EFI|isolinux|md5sum.txt) continue;; esac
  cp -a --reflink=auto "$item" .
done
for file in install.amd/{vmlinuz,initrd.gz,gtk/initrd.gz}; do test -s "$file"; done
theme=boot/grub/prism
mkdir -p "$theme"
cp -r "$art"/. "$theme/"
cp "$src/theme.txt" "$theme/"
cp "$src/grub.cfg" boot/grub/
for size in 14 18 32; do
  grub-mkfont -s "$size" -r 32-126 -o "$theme/$size.pf2" \
    /usr/share/fonts/truetype/dejavu/DejaVuSans.ttf
done
find . -type f ! -path ./md5sum.txt -exec md5sum {} + > md5sum.txt
"$grub/bin/grub-mkrescue" -d "$grub/lib/grub/x86_64-efi" \
  -o "$output" "$stage" -volid PRISM_GRUB_TEST
