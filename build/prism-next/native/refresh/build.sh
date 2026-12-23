#!/bin/bash
# Run one component at a time inside a disposable sid build root with /proc.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
repo=$(realpath "$here/../../../..")
src=$(realpath "${1:?verified source directory}")
component=${2:?sddm, calamares, live, speech, rdp, office or eds}
mkdir "${3:?new build directory}"
cd "$3"
export DEBIAN_FRONTEND=noninteractive
export DEB_BUILD_OPTIONS="nocheck nodoc noautodbgsym parallel=${JOBS:-8}"
verify() {
    (cd "$src"; grep -E "  ($1)" "$here/sources.sha256" | sha256sum -c -)
}
unpack() {
    verify "${1}_"
    dpkg-source -x "$src"/"$1"_*.dsc "$1"
    cd "$1"
}
case "$component" in
sddm|calamares)
    unpack "$component"
    apt-get -y --no-install-recommends build-dep ./
    for patch in "$repo"/build/patches/"$component"/*.patch; do
        patch -p1 --batch --fuzz=0 --no-backup-if-mismatch <"$patch"
    done
    if [[ $component == calamares ]]; then
        patch -p1 --batch --fuzz=0 <"$here/live-layout.patch"
        sed -i '1s/)/+prismos18)/' debian/changelog
        sed -i 's/-DKDE_INSTALL_USE_QT_SYS_PATHS=ON/& -DWITH_QT6=ON/' debian/rules
        sed -i '/^import Qt5Compat.GraphicalEffects$/d' src/modules/welcomeq/welcomeq-qt6.qml
    else
        sed -i '1s/)/+prismos1)/' debian/changelog
    fi
    export QT_QPA_PLATFORM=offscreen
    ;;
live)
    cp -r "$repo/packages/prismos-live" .
    cd prismos-live
    find . -type f -exec chmod 0644 {} +
    chmod 755 debian/rules
    sed -i '1s/0.1.6)/0.1.6+native2)/' debian/changelog
    sed -i '/^Depends:$/a\ libglib2.0-bin,\n libkf6config-bin,' debian/control
    cp "$here/live-layout" files/session/
    echo 'files/session/live-layout usr/libexec/prismos-live/' >>debian/install
    printf '\tchmod 755 debian/prismos-live/usr/libexec/prismos-live/live-layout\n' >>debian/rules
    sed -i '/^if .* = install /,$s/ --locale1 / /; /^if .* = install /i /usr/libexec/prismos-live/live-layout' files/session/live-session
    grep -Fxq '/usr/libexec/prismos-live/live-layout' files/session/live-session
    sed -i '/^#/d;s/ --locale1$//' files/systemd/user-kwin/prismos-live-locale1.conf
    ;;
speech)
    cp -r "$repo/packages/prismos-speech" .
    cd prismos-speech
    find . -type f -exec chmod 0644 {} +
    chmod 755 debian/rules
    grep -q '^prismos-speech (0.1.4)' debian/changelog
    sed -i '1s/0.1.4)/0.1.4+native314.1)/' debian/changelog
    sed -i 's/3.14)/3.15)/;s/3.13~/3.14~/' debian/control
    sed -i "s/3.13, trixie's Python/3.14/;s/cp313/cp314/g;s|92/74/1f7c51522822e93aa91f633ebcd75688e2deebeca5901b2e6da8a8c5ad7c|94/b5/cd55e7f1dfcf2e5fbf3a6915a8c6b4cf81df091e81de2db40e58357ffba4|;s/02ea12a28c069ea8510093d95a7f6ff8126bfd9fc5c0d3381c03b80fb2b424ba/48b878f9551d465aa79ee94ecaf49a1f6b5d27f2975efa775ded374db14d0af1/;s/27780404/27780528/;s/+ ORT_VERSION)/+ ORT_VERSION + '-cp314')/" files/layout.py
    ;;
rdp)
    verify 'freerdp3_|freerdp-3'
    dpkg-source -x "$src"/freerdp3_*.dsc packaging
    tar xf "$src/freerdp-3.35.0.tar.gz"
    cd freerdp-3.35.0
    cp -r ../packaging/debian .
    # The SDL fix has been upstreamed. Preserve the shared-drive patch.
    grep -A4 SDL_EVENT_PINCH_UPDATE client/SDL/SDL3/sdl_utils.cpp | grep -F 'SDL_VERSION_ATLEAST(3, 5, 0)'
    sed -i '/^client-sdl-guard-events-with-unknown-target.patch$/d' debian/patches/series
    cp "$repo/build/patches/freerdp3/20-drive-linux-files-hidden.patch" debian/patches/
    echo 20-drive-linux-files-hidden.patch >>debian/patches/series
    sed -i '1s/3.34.1+dfsg-2)/3.35.0-1+prismos1)/' debian/changelog
    for pkg in $(cut -d' ' -f1 "$here/rdp.symbols" | sort -u); do
        file=debian/$pkg.symbols
        (head -2 "$file"; { tail -n+3 "$file"; awk -v pkg="$pkg" '$1==pkg {print "",$2,$3}' "$here/rdp.symbols"; } | LC_ALL=C sort -u) >"$file.new"
        mv "$file.new" "$file"
    done
    dpkg-source --before-build .
    apt-get -y --no-install-recommends build-dep ./
    ;;
eds)
    # Preserve the ABI used by Prism Mail, Calendar, People and Exchange.
    unpack evolution-data-server
    apt-get -y --no-install-recommends build-dep ./
    sed -n '/^        # The lists below divide Debian.s install list/,/^STANZA$/p' "$repo/build/build.sh" >../split.sh
    grep -q '^Package: evolution-data-server-core$' ../split.sh
    bash -e ../split.sh
    sed -i '1s/)/+prismos2)/' debian/changelog
    ;;
office)
    unpack libreoffice
    apt-get -y --no-install-recommends -P nocheck,nodoc,noinsttest build-dep ./
    for patch in "$repo"/build/patches/libreoffice/*.patch; do
        patch --batch --no-backup-if-mismatch -p1 --fuzz=0 <"$patch"
    done
    # Qt 6.11 renamed the service used to parent portal dialogs.
    sed -i 's/qgenericunixservices_p.h/qdesktopunixservices_p.h/;s/QGenericUnixServices/QDesktopUnixServices/' vcl/qt5/QtFilePicker.cxx
    grep -Fq 'dynamic_cast<QDesktopUnixServices*>' vcl/qt5/QtFilePicker.cxx
    sed -i '1s/4:26.8.4.1-1)/4:26.8.4.1-1+prismos1)/' debian/changelog
    export DEB_BUILD_PROFILES="nocheck nodoc noinsttest"
    exec dpkg-buildpackage -us -uc -B -R'debian/rules BUILD_NOGUI_PACKAGES=n'
    ;;
*) exit 2 ;;
esac
dpkg-buildpackage -b -us -uc
if [[ $component == calamares ]]; then
    for module in keyboard keyboardq; do
        grep -aFq 'Could not apply keyboard layout to the live desktop' \
            debian/calamares/usr/lib/*/calamares/modules/"$module"/libcalamares_viewmodule_"$module".so
    done
fi
