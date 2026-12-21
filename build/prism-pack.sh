#!/bin/bash
# Build a fresh unsigned development ISO from the staged Prism filesystem.
set -euo pipefail
test -e /.dockerenv
cd /work
test -f root/etc/wildos/32bit
# Do not publish a stale release package from a reused staging tree.
cmp /src/packages/wildos-base/files/notes.json root/usr/share/wildos/notes.json
revision=$(python3 -c 'import json; print(json.load(open("root/usr/share/wildos/notes.json"))["builds"][0]["build"])')
dpkg-query --admindir=/work/root/var/lib/dpkg -W -f='${Version}\n' wildos-base | grep -E "\\+r${revision}$"
test ! -e root/live-initrd.img
for d in root/{sys,dev,proc}; do if mountpoint -q "$d"; then exit 1; fi; done
export GRUB_ROOT=/work/boottools
mkdir -p "$GRUB_ROOT"
for f in p/grub{2-common,-pc-bin}_*.deb p/libefi*.deb; do dpkg-deb -x "$f" "$GRUB_ROOT"; done
export LD_LIBRARY_PATH="$GRUB_ROOT/usr/lib/x86_64-linux-gnu"
"$GRUB_ROOT/usr/bin/grub-mkimage" --version | grep '2.14'
SRC=/src WORK=/work VOLID=PRISMOS VERSION=${PRISM_VERSION:-0.1-dev}
stage=$(mktemp -d /work/iso.XXXXXXXX)
mkdir -p "$stage"/{boot/grub,LiveOS,pool/{efi,bios}}
cp -r tree/live "$stage/"
cp tree/pool/efi/shim*.deb p/grub-efi*.deb "$stage/pool/efi/"
cp p/grub-pc*.deb "$stage/pool/bios/"
LANGUAGES=/src/packages/wildos-live/files/languages
grep -v '^#' "$LANGUAGES" | awk -F '\t' '{
    printf "    menuentry \"%s\" --class wildos-lang-%s {\n        set wildos_lang=%s\n        export wildos_lang\n        configfile /boot/grub/grub.cfg\n    }\n", $3, $1, $1
}' > "$WORK/grub-languages.cfg"
sed "s/@VOLID@/$VOLID/g; s/@VERSION@/$VERSION/g" "$SRC/build/iso/grub.cfg" \
    | sed -e "/^@LANGUAGES@\$/{r $WORK/grub-languages.cfg" -e 'd}' > "$stage/boot/grub/grub.cfg"
bash "$SRC/packages/wildos-branding/tools/grub-theme.sh" usb "$stage/boot/grub/themes/wildos" \
    "$SRC/branding/logo/wild-os-icon.svg" "${PRISM_DISPLAY_VERSION:-$VERSION}" "$LANGUAGES"
mksquashfs root "$stage/LiveOS/squashfs.img" -no-progress -noappend -processors 8 -comp zstd -Xcompression-level 5 -b 1M \
    -wildcards -e 'proc/*' 'sys/*' 'dev/*' 'run/*' 'tmp/*'
name=prism-os-$VERSION-amd64.iso
export PRISM_MEDIA_NAME="Prism OS ${PRISM_DISPLAY_VERSION:-$VERSION} by sysVoid"
bash /src/build/iso/make-iso.sh "$stage" "$stage.iso" "$VOLID"
checkisomd5 "$stage.iso" </dev/null
hash=$(sha256sum "$stage.iso")
tmp=$(mktemp "/out/.$name.XXXXXXXX")
cp "$stage.iso" "$tmp"
test "$(stat -c %s "$stage.iso")" = "$(stat -c %s "$tmp")"
# Read the Windows bind mount in bounded chunks under WSL.
actual=$(dd if="$tmp" bs=1M status=none | sha256sum)
test "${actual%% *}" = "${hash%% *}"
mv "$tmp" "/out/$name"
printf '%s  %s\n' "${hash%% *}" "$name" >"/out/$name.sha256"
