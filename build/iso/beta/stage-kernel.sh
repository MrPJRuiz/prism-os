#!/bin/bash
set -euo pipefail
root=${1:?}
grep -qx 'Suites: beta' "$root/etc/apt/sources.list.d/prismos.sources" || exit 0
k=7.4-amd64
digest=bf26df1e83d422e248d80aec70478358226562f8404caceb6cbbf89291881b4f
echo "$digest  $root/boot/vmlinuz-$k" | sha256sum -c -
# Debian hard-links the two names. The installer extracts /boot to ext4
# and /usr to Btrfs, so a hard link between them cannot be restored.
module_image="$root/usr/lib/modules/$k/vmlinuz"
if [[ "$module_image" -ef "$root/boot/vmlinuz-$k" ]]; then
    copy=$(mktemp "$root/usr/lib/modules/$k/vmlinuz.XXXXXX")
    cp -p "$module_image" "$copy"
    mv -f "$copy" "$module_image"
fi
cmp "$root/boot/vmlinuz-$k" "$module_image"
payload="$root/usr/share/prism-beta-graphics"
mkdir -p "$payload"
printf '%s %s\n' "$k" "$digest" >"$payload/debian-kernel"
rm -f -- "$payload/linux.deb"

install -Dm644 /dev/null "$root/etc/prismos/single-boot"
base=/src/packages/prismos-base/files
settings=/src/packages/prismos-settings/data
install -m755 "$settings"/{anticheat-check,driver-key,settings-wifi-driver,settings-graphics-driver} \
    /src/packages/prismos-branding/files/libexec/security-status "$root/usr/libexec/prismos/"
install -m644 "$settings/prismos-driver-key.service" "$root/usr/lib/systemd/system/"
installer=/src/packages/prismos-installer/files/libexec
install -m755 "$base/grub/10_prismos" /src/packages/prismos-recovery/files/grub/15_prismos_recovery "$root/usr/lib/prismos/grub.d/"
install -m644 "$base/grub/single-boot" "$root/usr/lib/prismos/grub.d/"
install -m755 "$base/libexec/prism-efi" "$base/libexec/prism-mok-retire" "$root/usr/libexec/prismos/"
install -m755 "$installer"/{check-computer,install-bootloader-packages,graphics,finalize-target} "$root/usr/libexec/prismos-installer/"
install -m755 /src/build/iso/beta/target-boot "$root/usr/libexec/prismos-installer/"
