#!/bin/bash
# Inspect the finished ISO, independently of the staging tree. Use the
# trusted Prism signing key from the builder, never one extracted from media.
set -euo pipefail
iso=$(realpath "${1:?ISO path}")
key=$(realpath "${2:?trusted Prism archive key}")
suite=${3:-beta}
case "$suite" in stable|beta) ;; *) exit 2 ;; esac
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
checkisomd5 "$iso" </dev/null
cd "$scratch"
xorriso -osirrox on -indev "$iso" -extract / . >extract.log 2>&1 || { tail extract.log; exit 1; }
sqv --keyring "$key" LiveOS/reset.sha256.sig LiveOS/reset.sha256
sha256sum --check LiveOS/reset.sha256
grub-script-check boot/grub/grub.cfg
sbverify --list live/vmlinuz | grep 'Debian Secure Boot Signer'
test -s EFI/boot/bootx64.efi
test -s EFI/boot/grubx64.efi
test -s EFI/boot/mmx64.efi
fs=LiveOS/squashfs.img
test "$(stat -c %s "$fs")" -lt 4294967296
unsquashfs -l "$fs" >paths
for p in usr/bin/{prismos-welcome,calamares} usr/lib/prismos/startup-manager \
    usr/libexec/prismos-installer/target-boot usr/libexec/prismos-live/install-session \
    usr/lib/systemd/system/prism-install.service usr/share/wallpapers/PrismIdle/day-4K.png \
    etc/dracut.conf.d/91-prism-target.conf; do
    grep -Fxq "squashfs-root/$p" paths || { echo "Missing $p" >&2; exit 1; }
done
if grep -E '(620\.70\.10.*\.deb|/var/lib/dkms/mok.key|/NVIDIA-Linux-.*\.run)$' paths; then
    exit 1
fi
unsquashfs -cat "$fs" etc/apt/sources.list.d/prismos.sources | grep -Fx "Suites: $suite"
unsquashfs -cat "$fs" usr/share/prism-offline/driver-version | grep -Fx 620.85.02
sha256sum "$iso"
