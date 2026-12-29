#!/bin/bash
# Reuse RC6 roots only with the matching native SDK output.
set -euo pipefail
root=$(realpath "${1:?root}")
bin=${2:?native binaries and Debian Broadcom package}
cd /src/packages
helpers=$root/usr/libexec/prismos
install -m755 "$bin"/{prismos-setup-wallet,prismos-dialogs} prismos-setup/data/prismos-wallet-login \
    prismos-settings/data/{driver-check,settings-wifi-driver} prismos-base/files/libexec/rebuild-startup "$helpers/"
install -m644 prismos-setup/data/prismos-setup-wallet.service "$root/usr/lib/systemd/user/"
install -m755 prismos-installer/files/libexec/graphics "$root/usr/libexec/prismos-installer/"
install -m755 "$bin"/{prismos-settings,prismos-store,plasma-shutdown} "$root/usr/bin/"
plugin=usr/lib/x86_64-linux-gnu/qt6/plugins/kwin/plugins/prismos_lidtouchpad.so
install -m755 "$bin/prismos_lidtouchpad.so" "$root/$plugin"
install -m644 /src/build/iso/beta/broadcom-sta.conf "$root/etc/dkms/"
deb=$root/usr/share/prism-offline/broadcom-sta-dkms.deb
install -m644 "$bin/broadcom-sta-dkms.deb" "$deb"
hash=$(sed -n 's/^WIFI_HASH=//p' "$helpers/settings-wifi-driver")
echo "$hash  $deb" | sha256sum -c -
for pkg in base branding startup recovery; do
    hook="$root/var/lib/dpkg/info/prismos-$pkg.postinst"
    sed -i -E 's@dracut --(force --regenerate-all|regenerate-all --force) >/dev/null 2>\&1@/usr/libexec/prismos/rebuild-startup all@g;s@dracut --force >/dev/null 2>\&1@/usr/libexec/prismos/rebuild-startup@g' "$hook"
    grep -q /usr/libexec/prismos/rebuild-startup "$hook"
done
for app in usr/bin/{prismos-settings,prismos-store,plasma-shutdown} usr/libexec/prismos/{prismos-setup-wallet,prismos-dialogs} "$plugin"; do
    libs=$(chroot "$root" ldd "/$app")
    if grep -F 'not found' <<<"$libs"; then exit 1; fi
done
