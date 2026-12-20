#!/bin/bash
# Refresh the saved .deb inputs in a disposable builder before staging.
set -euo pipefail
test -e /.dockerenv
cd /work
export LANG=C.UTF-8
mkdir -p native
bash /src/build/prism-next/windows-mode.sh
# Rebuild changed source packages, including every binary they produce.
# Keep the private Plasma runtime and Debian's own greeter plugins in sync.
python3 /src/tools/check-apps.py
for name in ui helpers base system-dialogs store settings report branding shell desktop desktop-view files installer capture startup mail office; do
    cp -r "/src/packages/wildos-$name" native/
    (
        cd "native/wildos-$name"
        if [[ $name == branding ]]; then
            mkdir -p branding
            cp -r /src/branding/. branding/
            cp -r /src/assets/backgrounds/prism-city /src/assets/artwork/prism-blue-sky.png /src/boot/prism branding/
        fi
        find . -type f -exec chmod 0644 {} +
        chmod 0755 debian/rules
        DEB_BUILD_OPTIONS="parallel=8 nocheck" dpkg-buildpackage -b -us -uc -d
    )
    mkdir -p previous-inputs
    version=$(dpkg-parsechangelog -l"native/wildos-$name/debian/changelog" -SVersion)
    while read -r binary; do
        for f in debs/"${binary}_"*.deb; do if [[ -f "$f" ]]; then mv "$f" previous-inputs/; fi; done
        cp "native/${binary}_${version}_"*.deb debs/
    done < <(awk '/^Package: / {print $2}' "native/wildos-$name/debian/control")
done

# Refresh data files in the saved package set without rebuilding unchanged binaries.
for name in recovery setup speech; do
    files=/src/packages/wildos-$name/files
    deb=(debs/wildos-"$name"_*.deb)
    dir=$(mktemp -d)
    dpkg-deb -R "${deb[0]}" "$dir"
    if [[ $name == setup ]]; then
        install -m755 /src/packages/wildos-setup/data/wildos-setup-session "$dir/usr/libexec/wildos/"
    elif [[ $name == speech ]]; then
        install -m644 /src/packages/wildos-speech/debian/wildos-speech.wildos-speech-fetch.service "$dir/usr/lib/systemd/system/"
    else
        install -m755 "$files/reset-copy" "$files/recovery-env" "$dir/usr/libexec/wildos/"
    fi
    (cd "$dir"; find . -type f ! -path './DEBIAN/*' -printf '%P\0' | sort -z | xargs -0 md5sum >DEBIAN/md5sums)
    if [[ $name == recovery ]]; then
        version=$(dpkg-parsechangelog -l"/src/packages/wildos-$name/debian/changelog" -SVersion)
        sed -i "s/^Version:.*/Version: $version/" "$dir/DEBIAN/control"
        arch=$(dpkg-deb -f "${deb[0]}" Architecture)
        target="debs/wildos-${name}_${version}_${arch}.deb"
        if [[ ${deb[0]} != "$target" ]]; then
            mv "${deb[0]}" previous-inputs/
            deb=("$target")
        fi
    fi
    dpkg-deb --root-owner-group -Zzstd -z3 -b "$dir" "${deb[0]}"
done

# The locked update set was fetched with APT from authenticated repositories.
(cd /out/prism-upgrades && sha256sum -c /src/build/prism-next/updates.sha256)
while read -r hash package; do
    cp "/out/prism-upgrades/$package" debs/
done < /src/build/prism-next/updates.sha256
