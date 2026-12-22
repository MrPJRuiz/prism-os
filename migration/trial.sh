#!/bin/bash
# Prepare a single test boot. No repartition, firmware changes or replacement of the default OS.
set -euo pipefail
top=$(realpath -e "$1")
boot=$(realpath -e "$2")
root=$top/@.rc521
[[ $$ == 1 && $(findmnt -no FSROOT -M "$top") == / && $(findmnt -no FSTYPE -M "$top") == btrfs ]]
[[ $(findmnt -no FSTYPE -M "$boot") == ext4 ]]
grep -qx 'BUILD_ID=1.0-rc5.2.1' "$root/usr/lib/prismos/os-release"
test ! -e "$root/usr/sbin/policy-rc.d"
test -f "$root/var/lib/prismos/rc521-staged"
test ! -e "$boot/prism-trial"
test "$(findmnt -no UUID -M "$boot")" = "$(awk '$2=="/boot"{sub(/^UUID=/,"",$1);print $1}' "$root/etc/fstab")"
test "$(findmnt -no UUID -M "$top")" = "$(awk '$2=="/"{sub(/^UUID=/,"",$1);print $1}' "$root/etc/fstab")"
test "$(df --output=avail -B1 "$boot"|tail -1)" -gt 314572800
k=7.3.4+deb13-amd64
cmp "$boot/vmlinuz-$k" "$root/boot/vmlinuz-$k"
mount -t proc proc "$root/proc"
mount --bind /sys "$root/sys"
mount -o remount,bind,ro "$root/sys"
mount --bind /dev "$root/dev"
mount -t tmpfs tmpfs "$root/run"
chroot "$root" dracut --force --no-hostonly --no-hostonly-cmdline --zstd --add-drivers 'virtio_blk btrfs nvme' "/boot/initrd.img-$k" "$k"
chroot "$root" lsinitrd "/boot/initrd.img-$k" >"$root/run/initrd-list"
for module in btrfs virtio_blk nvme; do
    grep -q "/$module.ko" "$root/run/initrd-list"
done
for name in @cache @log @tmp @libvirt @winmode @reset; do
    test -z "$(btrfs subvolume list -o "$top/$name")"
    btrfs subvolume snapshot "$top/$name" "$top/$name.rc521"
done
btrfs subvolume create "$top/@snapshots.rc521"
# Keep the actual boot and EFI partitions unmounted in the trial. No shared swap.
sed -Ei '/[[:space:]]\/boot(\/efi)?[[:space:]]|[[:space:]]\/swap[[:space:]]|^\/swap\/swapfile/d; s@(subvol=/[^,]+),@\1.rc521,@' "$root/etc/fstab"
grep -q 'subvol=/@.rc521,' "$root/etc/fstab"
mkdir -m700 "$boot/prism-trial"
cp -a "$boot/grub/grub.cfg" "$boot/prism-trial/original.cfg"
cp -a "$boot/grub/grubenv" "$boot/prism-trial/original.env"
cp "$root/boot/initrd.img-$k" "$boot/prism-trial/initrd"
mount --bind "$boot" "$root/boot"
cd "$boot/grub"
grep -q 'save_env next_entry' grub.cfg
! grep -q 'prism-rc521' grub.cfg || exit 1
chroot "$root" grub-editenv /boot/grub/grubenv list >"$root/run/env-list"
if grep -Eq '^(next_entry|recordfail|env_block)=.+' "$root/run/env-list"; then exit 1; fi
cp -a grub.cfg grub.cfg.rc521
sed -n "/^menuentry 'Prism OS' /,/^}/p" grub.cfg |
    sed -E "1c menuentry 'Prism OS RC5.2.1 trial' --unrestricted --id prism-rc521 {
    s@rootflags=subvol=([^ ]+) @rootflags=subvol=\\1.rc521 @
    s@/initrd.img-[^ ]+@/prism-trial/initrd@
    s/wildos/prismos/g" >"$root/run/entry"
grep -Fq "linux"$'\t'"/vmlinuz-$k root=UUID=$(findmnt -no UUID -M "$top") ro rootflags=subvol=@.rc521 " "$root/run/entry"
grep -q 'initrd.*/prism-trial/initrd' "$root/run/entry"
cat "$root/run/entry" >>grub.cfg.rc521
chroot "$root" grub-script-check /boot/grub/grub.cfg.rc521
sync -f "$top"
sync -f "$boot"
mv -T grub.cfg.rc521 grub.cfg
sync -f "$boot"
chroot "$root" grub-editenv /boot/grub/grubenv set next_entry=prism-rc521
sync -f "$boot"
chroot "$root" grub-editenv /boot/grub/grubenv list | grep -x next_entry=prism-rc521
