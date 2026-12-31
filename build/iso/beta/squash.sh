#!/bin/bash
set -euo pipefail
bash /src/build/iso/beta/first-login.sh "$PWD/root"
bash /src/build/iso/beta/stage-login.sh "$PWD/root" "${PRISM_LOGIN_BIN:-/out/wallet-bin}"
bash /src/build/iso/beta/check-offline-install.sh root
for helper in settings-graphics-driver nvidia_channel.py anticheat-check settings-anticheat updates-background; do
    cmp "/src/packages/prismos-settings/data/$helper" "root/usr/libexec/prismos/$helper"
done
for pkg in prismos-base prismos-settings prismos-branding prismos-shell prismos-startup prismos-installs prismos-proton; do
    revision=1701
    if [[ $pkg != prismos-installs && $pkg != prismos-proton ]] && grep -qx 'Suites: beta' root/etc/apt/sources.list.d/prismos.sources; then revision=1703; fi
    chroot root dpkg-query -W -f='${Status} ${Version}\n' "$pkg" | grep -E "^install ok installed .+\+r${revision}$"
done
test -L root/usr/lib/systemd/system/multi-user.target.wants/prismos-boot-report.service
cmp /src/packages/prismos-settings/data/prismos-boot-report.service root/usr/lib/systemd/system/prismos-boot-report.service
test -x root/usr/libexec/prismos/mokutil-shim
cmp /src/packages/prismos-base/files/libexec/prism-enroll root/usr/sbin/prism-enroll
cmp /src/packages/prismos-installer/files/libexec/graphics root/usr/libexec/prismos-installer/graphics
for helper in prism-mok-retire prism-mok-review; do
    test -x "root/usr/libexec/prismos/$helper"
    cmp "/src/packages/prismos-base/files/libexec/$helper" "root/usr/libexec/prismos/$helper"
done
cmp /src/packages/prismos-base/files/libexec/prism-mok-review.desktop root/etc/xdg/autostart/prism-mok-review.desktop
test ! -e root/var/lib/prismos/driver-signing
chroot root dpkg --audit
test ! -s root/etc/machine-id
test ! -f root/var/lib/dkms/mok.key
test ! -f root/root/.ssh/authorized_keys
rm -f root/usr/sbin/policy-rc.d root/etc/dracut.conf.d/zz-build.conf
for dir in run/debs run dev proc sys;do mountpoint -q root/$dir && umount "root/$dir"; done
if findmnt -rn -o TARGET | grep -F "$PWD/root/"; then exit 1; fi
# Refreshed Beta roots can have newer packages than the base image.
# Record the actual versions for the permission prompt before sealing the ISO.
chroot root /bin/bash -eo pipefail < /src/build/hooks/88-image-manifest.sh
mksquashfs root media/LiveOS/squashfs.img -noappend -no-progress -comp zstd -Xcompression-level 15 -b 1M -processors 16 -mem 5G
stat -c %s media/LiveOS/squashfs.img
test "$(stat -c %s media/LiveOS/squashfs.img)" -lt 4294967296
