#!/bin/bash
# Refresh the saved .deb inputs in a disposable builder before staging.
set -euo pipefail
test -e /.dockerenv
cd /work
export LANG=C.UTF-8
mkdir -p native
bash /src/build/prism-next/windows-mode.sh
for name in ui helpers base system-dialogs store settings report; do
    cp -r "/src/packages/wildos-$name" native/
    (
        cd "native/wildos-$name"
        find . -type f -exec chmod 0644 {} +
        chmod 0755 debian/rules
        DEB_BUILD_OPTIONS="parallel=8 nocheck" dpkg-buildpackage -b -us -uc -d
    )
    mkdir -p previous-inputs
    for f in debs/wildos-"$name"_*.deb; do if [[ -f "$f" ]]; then mv "$f" previous-inputs/; fi; done
    cp native/wildos-"$name"_*.deb debs/
done

# Refresh data files in the saved package set without rebuilding unchanged binaries.
for name in branding recovery desktop installer settings office setup speech; do
    files=/src/packages/wildos-$name/files
    deb=(debs/wildos-"$name"_*.deb)
    dir=$(mktemp -d)
    dpkg-deb -R "${deb[0]}" "$dir"
    if [[ $name == branding ]]; then
        install -m644 "$files/sddm/wildos/Main.qml" "$dir/usr/share/sddm/themes/wildos/"
        install -m755 "$files/libexec/update-status" "$dir/usr/libexec/wildos/"
    elif [[ $name == office ]]; then
        (cd /src/packages/wildos-office/templates
         for template in */*.ot[stp]; do
             install -m644 "$template" "$dir/usr/share/wildos-office/templates/$template"
         done)
    elif [[ $name == setup ]]; then
        install -m755 /src/packages/wildos-setup/data/wildos-setup-session "$dir/usr/libexec/wildos/"
    elif [[ $name == speech ]]; then
        install -m644 /src/packages/wildos-speech/debian/wildos-speech.wildos-speech-fetch.service "$dir/usr/lib/systemd/system/wildos-speech-fetch.service"
    elif [[ $name == desktop ]]; then
        install -m644 "$files/chromium-scale/wildos-chromium-scale.path" "$dir/usr/lib/systemd/user/"
    elif [[ $name == installer ]]; then
        install -m644 "$files/calamares/branding/wildos/branding.desc" "$dir/etc/calamares/branding/wildos/"
    elif [[ $name == settings ]]; then
        data=/src/packages/wildos-settings/data
        install -m644 "$data/72-wildos-driver-check.rules" "$dir/usr/lib/udev/rules.d/"
        install -m644 "$data/wildos-driver-check.service" "$data/wildos-driver-hotplug.timer" "$dir/usr/lib/systemd/system/"
    else
        version=$(dpkg-parsechangelog -l"/src/packages/wildos-recovery/debian/changelog" -SVersion)
        sed -i "s/^Version:.*/Version: $version/" "$dir/DEBIAN/control"
        install -m755 "$files/reset-copy" "$dir/usr/libexec/wildos/"
    fi
    (cd "$dir"; find . -type f ! -path './DEBIAN/*' -printf '%P\0' | sort -z | xargs -0 md5sum >DEBIAN/md5sums)
    if [[ $name == recovery && ${deb[0]} != debs/wildos-recovery_${version}_amd64.deb ]]; then
        mv "${deb[0]}" previous-inputs/
        deb=("debs/wildos-recovery_${version}_amd64.deb")
    fi
    dpkg-deb --root-owner-group -Zzstd -z3 -b "$dir" "${deb[0]}"
done

# The locked update set was fetched with APT from authenticated repositories.
(cd /out/prism-upgrades && sha256sum -c /src/build/prism-next/updates.sha256)
while read -r hash package; do
    cp "/out/prism-upgrades/$package" debs/
done < /src/build/prism-next/updates.sha256
