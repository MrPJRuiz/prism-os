#!/bin/bash
# Run in a disposable Debian build root with the 6.8.4 development packages.
set -euo pipefail
src=$(realpath "$(dirname "$0")/../../..")
profile=$src/build/prism-next
archive=$(realpath "${1:?path to kwin-6.8.4.tar.xz}")
dest=${2:?new build directory}
mkdir "$dest"
cd "$dest"
[[ $(dpkg-query -W -f='${Version}' kwin-dev) == 4:6.8.4-* ]]
hash=$(awk '$2=="kwin.tar.xz"{print $1}' "$profile/sources.sha256")
printf '%s  %s\n' "$hash" "$archive" | sha256sum -c -
mkdir headers
tar xf "$archive" -C headers --strip-components=2 \
    kwin-6.8.4/src/{backends/libinput/device.h,tabbox/{tabbox,tabboxconfig,tabboxhandler}.h}
modules=(shell overlays taskmanager notes ui settings desktop welcome branding)
for name in "${modules[@]}"; do
    cp -r "$src/packages/prismos-$name" .
    # Windows mounts mark debhelper manifests executable, which runs them as scripts.
    find "prismos-$name" -type f -exec chmod 0644 {} +
    chmod 755 "prismos-$name/debian/rules"
done
git apply "$profile/shell.patch"
sed -i '\| opt/prism68/|d' prismos-desktop/debian/links
cp -r "$src/branding" prismos-branding/
cp -r "$src/assets/backgrounds/prism-idle" "$src/assets/artwork/prism-blue-sky.png" \
    "$src/boot/prism" prismos-branding/branding/
# Install the 6.8 keyboard API in the system lock screen and omit SDK copies.
sed -i '/# Plasma looks in the private SDK/,/org.prismos.tray/d
    /# Use the same lock screen/,/sed -i .*lock-ui\/plasma68/c\	patch --batch --no-backup-if-mismatch --fuzz=0 debian/prismos-branding/usr/share/plasma/look-and-feel/org.prismos.desktop/contents/lockscreen/LockScreenUi.qml < tools/lockscreen68.patch' prismos-branding/debian/rules
sed -i '/^Build-Depends:/s/$/ libdrm-dev, libepoxy-dev, libkglobalacceld-dev, libvulkan-dev,/' prismos-shell/debian/control
# Qt 6.11 incorporates the Wayland headers and tools into qt6-base-dev.
sed -i '/^ qt6-wayland-dev\(-tools\)\?,$/d' prismos-overlays/debian/control
sed -i 's|dh_auto_configure -- |dh_auto_configure -- -DPRISM_KWIN_HEADERS=$(CURDIR)/../headers |' prismos-shell/debian/rules
logout=usr/share/plasma/shells/org.kde.plasma.desktop/contents/logout
sed -i "/^REPLACED=\"$/a /$logout/Logout.qml" prismos-shell/debian/{preinst,postrm}
install -m644 "$profile/native/Logout.qml" prismos-shell/Logout.qml
printf '\nLogout.qml %s/\n' "$logout" >>prismos-shell/debian/install
mkdir -p applets
for p in plasma-desktop plasma-workspace; do
    file="$(dirname "$archive")/$p.tar.xz"
    hash=$(awk -v name="$p.tar.xz" '$2==name{print $1}' "$profile/sources.sha256")
    printf '%s  %s\n' "$hash" "$file" | sha256sum -c -
    mkdir -p "applets/$p"
    tar xf "$file" -C "applets/$p" --strip-components=1 "$p-6.8.4/applets"
done
tar xf "$(dirname "$archive")/plasma-desktop.tar.xz" -C applets/plasma-desktop --strip-components=1 plasma-desktop-6.8.4/kcms/recentFiles
cmake -S "$profile" -B applets/build -DPRISM_NATIVE=ON -DSOURCES="$PWD/applets" \
    -DCMAKE_INSTALL_PREFIX=/usr -DQT6_INSTALL_QML=lib/x86_64-linux-gnu/qt6/qml -DCMAKE_BUILD_TYPE=Release
cmake --build applets/build -j"${JOBS:-8}"
cat >>prismos-shell/debian/rules <<'MAKE'

execute_after_dh_install:
	DESTDIR=$(CURDIR)/debian/prismos-shell cmake --install ../applets/build
MAKE
export QT_QPA_PLATFORM=offscreen
for name in "${modules[@]}"; do
    (
        cd "prismos-$name"
        version=$(dpkg-parsechangelog -SVersion)
        printf 'prismos-%s (%s+plasma684.1) experimental; urgency=medium\n\n  * Build for native Plasma 6.8.4.\n\n -- Prism OS Developers <updates@sysvoid.com>  %s\n\n' \
            "$name" "$version" "$(dpkg-parsechangelog -SDate)" >debian/changelog.new
        cat debian/changelog >>debian/changelog.new
        mv debian/changelog.new debian/changelog
        dpkg-buildpackage -b -us -uc -J"${JOBS:-8}"
    ) >"$name.log" 2>&1 || { tail -30 "$name.log"; exit 1; }
done
