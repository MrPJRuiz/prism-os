#!/bin/bash
# Run in the Beta staging directory before packing the live filesystem.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
grep -Exq 'Suites: (stable|beta)' root/etc/apt/sources.list.d/prismos.sources
test -d root/proc/self/fd && test -d root/dev/fd || exit 1
grep '  pool/grub' "$here/boot-stack.sha256" | sha256sum -c -
test "$(find pool -maxdepth 1 -name 'grub*.deb' | wc -l)" = 8
# Debian moved utilities between grub2-common and grub-common. Unpack
# grub-common last so the transition from 2.14 retains grub-mkconfig.
work=$(mktemp -d root/tmp/grub-stage.XXXXXXXX)
trap 'rm -f "$work"/*.deb; rmdir "$work"' EXIT
cp pool/grub{2,}-common_*.deb "$work/"
unshare --net -- chroot root /bin/bash -se "/tmp/${work##*/}" <<'EOF'
export DEBIAN_FRONTEND=noninteractive LC_ALL=C
dpkg --force-confold --unpack "$1"/grub2-common_*.deb "$1"/grub-common_*.deb
dpkg --force-confold --configure grub-common grub2-common
grub-mkconfig --version | grep -F '2.12-9+deb13u4'
grub-editenv --version
# The signed 2.12 EFI loader does not embed bli. Its optional boot
# interface hook would try loading an external module under lockdown.
chmod -x /etc/grub.d/25_bli
EOF
mkdir -p media/pool/{bios,efi}
rm -f media/pool/efi/grub-efi*.deb media/pool/bios/grub-pc*.deb
cp pool/grub-pc*.deb media/pool/bios/
cp pool/grub-efi*.deb media/pool/efi/
