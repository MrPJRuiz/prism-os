#!/bin/bash
# Inspect the finished ISO, independently of the staging tree. Use the
# trusted Prism signing key from the builder, never one extracted from media.
set -euo pipefail
drivers=$(realpath "$(dirname "$0")/../../../packages/prismos-settings/data")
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
if [[ $suite == beta ]]; then
    # Settings can be unpacked again after stage.sh. Check the final consumers
    # of the cache as well as the package version in the cache itself.
    for helper in settings-graphics-driver nvidia_channel.py; do
        unsquashfs -cat "$fs" "usr/libexec/prismos/$helper" | cmp "$drivers/$helper" -
    done
    grep -Fxq squashfs-root/usr/share/prism-offline/supported-gpus.json paths
fi
sha256sum "$iso"
