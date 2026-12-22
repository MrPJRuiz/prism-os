#!/bin/bash
# Run from a trusted, root-owned extraction, inside unshare --mount --propagation private.
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"
[[ $EUID == 0 && $(findmnt -no FSROOT /) == /@ && $(findmnt -no FSROOT /home) == /@home ]]
[[ $(findmnt -no UUID /) == "$(findmnt -no UUID /home)" ]]
[[ $(findmnt -no FSTYPE /boot) == ext4 ]]
[[ $(uname -r) == 7.3.4+deb13-amd64 ]]
test -z "$(dpkg --audit)"
test -z "$(lslocks -n -o PATH | grep -E '/(dpkg|apt)/.*lock' || true)"
test ! -e /boot/prism-trial
dir=$(mktemp -d /run/prism-rc521.XXXXXX)
mount -o subvolid=5 "UUID=$(findmnt -no UUID /)" "$dir"
for name in @ @home @cache @log @tmp @libvirt @winmode @reset @snapshots; do
    test ! -e "$dir/$name.rc521"
done
sha256sum /boot/grub/grub.cfg /var/lib/dpkg/status /etc/fstab >"$dir/.rc521-before"
sync
unshare --mount --pid --fork --net bash stage.sh "$dir" /boot ../debs
python3 verify-home.py "$dir/@home.rc521-original" "$dir/@home.rc521"
sha256sum -c "$dir/.rc521-before"
cmp /etc/machine-id "$dir/@.rc521/etc/machine-id"
if test -f /etc/ssh/ssh_host_ed25519_key.pub; then
    cmp /etc/ssh/ssh_host_ed25519_key.pub "$dir/@.rc521/etc/ssh/ssh_host_ed25519_key.pub"
fi
grep -Fx "$(grep '^Suites:' /etc/apt/sources.list.d/wildos.sources)" "$dir/@.rc521/etc/apt/sources.list.d/prismos.sources"
echo "Ready for one trial boot. No reboot has been scheduled."
