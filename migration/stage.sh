#!/bin/bash
# Only the snapshots are upgraded. Use private mount, PID and network namespaces.
set -euo pipefail
top=$(realpath -e "$1")
boot=$(realpath -e "$2")
payload=$(realpath -e "$3")
here=$(dirname "$(realpath "$0")")
[[ $$ == 1 && $(findmnt -no FSROOT -M "$top") == / && $(findmnt -no FSTYPE -M "$top") == btrfs ]]
[[ $(findmnt -no FSTYPE -M "$boot") == ext4 ]]
grep -qx 'BUILD_ID=1.0-rc5.1' "$top/@/usr/lib/wildos/os-release"
(cd "$payload"; sha256sum --strict -c SHA256SUMS --quiet)
test -z "$(find "$top/@/var/lib/dpkg/updates" -type f -print -quit)"
for dir in @ @home; do
    test ! -e "$top/$dir.rc521"
    test -z "$(btrfs subvolume list -o "$top/$dir")"
done
test "$(findmnt -no UUID -M "$boot")" = "$(awk '$2=="/boot"{sub(/^UUID=/,"",$1); print $1}' "$top/@/etc/fstab")"
test "$(findmnt -no UUID -M "$top")" = "$(awk '$2=="/"{sub(/^UUID=/,"",$1); print $1}' "$top/@/etc/fstab")"
test "$(df --output=avail -B1 "$top" | tail -1)" -gt 12884901888
root=$top/@.rc521
btrfs subvolume snapshot "$top/@" "$root"
btrfs subvolume snapshot "$top/@home" "$top/@home.rc521"
btrfs subvolume snapshot -r "$top/@home.rc521" "$top/@home.rc521-original"
mount --bind "$top/@home.rc521" "$root/home"
mount -t tmpfs tmpfs "$root/run"
mount -t proc proc "$root/proc"
mount --bind /sys "$root/sys"
mount -o remount,bind,ro "$root/sys"
mount -t tmpfs tmpfs "$root/dev"
for d in null zero random urandom tty; do
    touch "$root/dev/$d"
    mount --bind "/dev/$d" "$root/dev/$d"
done
ln -s /proc/self/fd "$root/dev/fd"
mkdir "$root/run/upgrade"
mount --bind "$payload" "$root/run/upgrade"
mount -o remount,bind,ro "$root/run/upgrade"
touch "$root/run/isolated-rc521"
cp "$here/transition.py" "$root/run/"
cp -a "$boot"/config-* "$boot"/vmlinuz-* "$root/boot/"
test ! -e "$root/usr/sbin/policy-rc.d"
printf '#!/bin/sh\nexit 101\n' >"$root/usr/sbin/policy-rc.d"
chmod 755 "$root/usr/sbin/policy-rc.d"
export DEBIAN_FRONTEND=noninteractive SYSTEMD_OFFLINE=1 LC_ALL=C
chroot "$root" python3 -u /run/transition.py
unlink "$root/usr/sbin/policy-rc.d"
touch "$root/var/lib/prismos/rc521-staged"
sync -f "$top"
