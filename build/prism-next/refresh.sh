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
for name in ui helpers base system-dialogs store settings link overlays recovery remote welcome setup report branding shell edgewidgets av1 desktop desktop-view files installer live capture startup mail office proton appbridge installs portal; do
    cp -r "/src/packages/prismos-$name" native/
    (
        cd "native/prismos-$name"
        if [[ $name == remote ]]; then
            mkdir -p rdp-engine
            cp -r /src/packages/prismos-rdp/{engine.cmake,src} rdp-engine/
        fi
        if [[ $name == branding ]]; then
            mkdir -p branding
            cp -r /src/branding/. branding/
            cp -r /src/assets/backgrounds/prism-idle /src/assets/artwork/prism-blue-sky.png /src/boot/prism branding/
        fi
        find . -type f -exec chmod 0644 {} +
        chmod 0755 debian/rules
        DEB_BUILD_OPTIONS="parallel=8 nocheck" dpkg-buildpackage -b -us -uc -d
    )
    mkdir -p previous-inputs
    version=$(dpkg-parsechangelog -l"native/prismos-$name/debian/changelog" -SVersion)
    while read -r binary; do
        for f in debs/"${binary}_"*.deb; do if [[ -f "$f" ]]; then mv "$f" previous-inputs/; fi; done
        cp "native/${binary}_${version}_"*.deb debs/
    done < <(awk '/^Package: / {print $2}' "native/prismos-$name/debian/control")
done

# Only speech is a data-only refresh. Recovery now also installs systemd
# drop-ins, a helper executable and maintainer scripts.
deb=(debs/prismos-speech_*.deb)
dir=$(mktemp -d)
dpkg-deb -R "${deb[0]}" "$dir"
install -m644 /src/packages/prismos-speech/debian/prismos-speech.prismos-speech-fetch.service "$dir/usr/lib/systemd/system/"
(cd "$dir"; find . -type f ! -path './DEBIAN/*' -printf '%P\0' | sort -z | xargs -0 md5sum >DEBIAN/md5sums)
dpkg-deb --root-owner-group -Zzstd -z3 -b "$dir" "${deb[0]}"
# The locked update set was fetched with APT from authenticated repositories.
(cd /out/prism-upgrades && sha256sum -c /src/build/prism-next/updates.sha256)
while read -r hash package; do
    cp "/out/prism-upgrades/$package" debs/
done < /src/build/prism-next/updates.sha256
