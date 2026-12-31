#!/bin/bash
# Reuse RC6 roots only with the matching native SDK output.
set -euo pipefail
root=$(realpath "${1:?root}")
bin=${2:?native binaries and Debian Broadcom package}
cd /src/packages
install -m644 /src/build/iso/beta/prism-install.service "$root/usr/lib/systemd/system/"
install -m755 prismos-installer/files/libexec/graphics "$root/usr/libexec/prismos-installer/"
plugin=usr/lib/x86_64-linux-gnu/qt6/plugins/kwin/plugins/prismos_lidtouchpad.so
for name in prismos-settings prismos-store plasma-shutdown; do
    if [[ $name == prismos-settings ]] && grep -qx 'Suites: beta' "$root/etc/apt/sources.list.d/prismos.sources"; then
        # The Beta Settings executable ships inside the verified native bundle.
        (cd "$root"; grep '  usr/bin/prismos-settings$' var/lib/dpkg/info/prismos-settings.md5sums | md5sum -c -)
    else
        cmp "$root/usr/bin/$name" "$bin/$name"
    fi
done
for name in prismos-setup-wallet prismos-dialogs; do
    cmp "$root/usr/libexec/prismos/$name" "$bin/$name"
done
cmp "$root/$plugin" "$bin/prismos_lidtouchpad.so"
cmp "$root/usr/share/prism-offline/broadcom-sta-dkms.deb" "$bin/broadcom-sta-dkms.deb"
for app in usr/bin/{prismos-settings,prismos-store,plasma-shutdown} usr/libexec/prismos/{prismos-setup-wallet,prismos-dialogs} "$plugin"; do
    libs=$(chroot "$root" ldd "/$app")
    if grep -F 'not found' <<<"$libs"; then exit 1; fi
done
