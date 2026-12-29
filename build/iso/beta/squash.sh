#!/bin/bash
set -euo pipefail
bash /src/build/iso/beta/check-offline-install.sh root
for helper in settings-graphics-driver nvidia_channel.py; do
    cmp "/src/packages/prismos-settings/data/$helper" "root/usr/libexec/prismos/$helper"
done
chroot root dpkg --audit
test ! -s root/etc/machine-id
test ! -f root/var/lib/dkms/mok.key
test ! -f root/root/.ssh/authorized_keys
rm -f root/usr/sbin/policy-rc.d root/etc/dracut.conf.d/zz-build.conf
for dir in run/debs run dev proc sys;do mountpoint -q root/$dir && umount "root/$dir"; done
if findmnt -rn -o TARGET | grep -F "$PWD/root/"; then exit 1; fi
mksquashfs root media/LiveOS/squashfs.img -noappend -no-progress -comp zstd -Xcompression-level 15 -b 1M -processors 16 -mem 5G
stat -c %s media/LiveOS/squashfs.img
test "$(stat -c %s media/LiveOS/squashfs.img)" -lt 4294967296
