#!/bin/bash
# Refresh the saved .deb inputs in a disposable builder before staging.
set -euo pipefail
test -e /.dockerenv
cd /work
export LANG=C.UTF-8
mkdir -p native
for name in base system-dialogs store settings; do
    cp -r "/src/packages/wildos-$name" native/
    (
        cd "native/wildos-$name"
        find . -type f -exec chmod 0644 {} +
        chmod 0755 debian/rules
        DEB_BUILD_OPTIONS="parallel=8 nocheck" dpkg-buildpackage -b -us -uc -d
    )
    cp native/wildos-"$name"_*.deb debs/
done

# Refresh data files in the saved package set without rebuilding unchanged binaries.
for name in branding recovery desktop installer settings; do
    files=/src/packages/wildos-$name/files
    deb=(debs/wildos-"$name"_*.deb)
    dir=$(mktemp -d)
    dpkg-deb -R "${deb[0]}" "$dir"
    if [[ $name == branding ]]; then
        install -m644 "$files/sddm/wildos/Main.qml" "$dir/usr/share/sddm/themes/wildos/"
        install -m755 "$files/libexec/update-status" "$dir/usr/libexec/wildos/"
    elif [[ $name == desktop ]]; then
        install -m644 "$files/chromium-scale/wildos-chromium-scale.path" "$dir/usr/lib/systemd/user/"
    elif [[ $name == installer ]]; then
        install -m644 "$files/calamares/branding/wildos/branding.desc" "$dir/etc/calamares/branding/wildos/"
    elif [[ $name == settings ]]; then
        data=/src/packages/wildos-settings/data
        install -m644 "$data/72-wildos-driver-check.rules" "$dir/usr/lib/udev/rules.d/"
        install -m644 "$data/wildos-driver-check.service" "$data/wildos-driver-hotplug.timer" "$dir/usr/lib/systemd/system/"
    else
        install -m755 "$files/reset-copy" "$dir/usr/libexec/wildos/"
    fi
    (cd "$dir"; find . -type f ! -path './DEBIAN/*' -printf '%P\0' | sort -z | xargs -0 md5sum >DEBIAN/md5sums)
    dpkg-deb --root-owner-group -Zzstd -z3 -b "$dir" "${deb[0]}"
done

# The locked update set was fetched with APT from authenticated repositories.
(cd /out/prism-upgrades && sha256sum -c /src/build/prism-next/updates.sha256)
while read -r hash package; do
    cp "/out/prism-upgrades/$package" debs/
done < /src/build/prism-next/updates.sha256
