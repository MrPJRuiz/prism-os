#!/bin/bash
# Run in a clean builder directory after staging and testing Still Light.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
out=/out/beta-1703/build
root=${PRISM_STILL_ROOT:-/still/root}
settings=${PRISM_SETTINGS_BIN:-/still/setobj/prismos-settings}
prev=/out/beta-1701/build
mkdir -p "$out"
mkdir base
dpkg-deb -R /out/beta-1702/build/prismos-base_*+r1702_all.deb base
hashes=$PWD/base/usr/share/prismos/flow3/hashes
(cd "$prev"; sha256sum -c "$hashes")
python3 /src/build/iso/beta/check-still-light.py "$root"
for kind in native full; do
    dpkg-deb -R "$prev/prismos-flow3-${kind}_1.0+r1701_amd64.deb" "$kind"
    (cd "$kind/usr/share/prismos-flow3"; sha256sum --quiet -c SHA256SUMS)
done
for pkg in prismos-{branding,shell,startup,settings}; do
    files=(native/usr/share/prismos-flow3/debs/"${pkg}_"*.deb)
    file=${files[0]##*/}
    cmp "${files[0]}" "full/usr/share/prismos-flow3/debs/$file"
    dpkg-deb -R "${files[0]}" "$pkg"
    (
        cd "$pkg"
        copy() { (cd "$root"; cp -a --parents "$@" "$OLDPWD/"); }
        case $pkg in
        prismos-branding)
            copy etc/xdg/{prismosrc,prismosedgewidgetsrc} etc/skel/{.face.icon,.config/prismosrc} \
                boot/grub/themes/prismos/{theme.txt,background.png} \
                usr/share/plymouth/themes/prismos/{greeting.png,v5/sky.png,v5/handoff.png} \
                usr/share/prismos/{avatar-default.png,avatar-default-256.png,avatars,still-light,lock-ui} \
                usr/share/sddm/themes/prismos/{Main.qml,components/PasswordPill.qml} \
                usr/share/wallpapers/{PrismIdle,PrismOS,PrismCity/setup.png} \
                usr/share/plasma/look-and-feel/org.prismos.desktop/contents/{layouts,lockscreen/MainBlock.qml,lockscreen/LockScreen.qml}
            for item in org.prismos.topbar/contents/ui/bar/items/WeatherItem.qml org.prismos.start/contents/ui/StartButton.qml org.prismos.clock/contents/ui/ClockButton.qml org.prismos.tasks/contents/ui/Task.qml; do
                copy "usr/share/plasma/plasmoids/$item"
            done
            echo /etc/xdg/prismosedgewidgetsrc >>DEBIAN/conffiles ;;
        prismos-shell)
            copy usr/share/plasma/shells/org.kde.plasma.desktop/contents/views/Panel.qml \
                usr/lib/x86_64-linux-gnu/qt6/qml/PrismOS/ScreenSavers/{libprismosscreensavers.so,qmldir} ;;
        prismos-startup) copy usr/share/prismos-startup/selector.png ;;
        prismos-settings) install -m755 "$settings" usr/bin/prismos-settings ;;
        esac
        sed -i 's/+flow3+r1701$/+flow3+r1703/' DEBIAN/control
        grep -q '^Version: .*+flow3+r1703$' DEBIAN/control
        find . -type f ! -path './DEBIAN/*' ! -path './etc/*' -printf '%P\0' | sort -z | xargs -0 md5sum >DEBIAN/md5sums
        sed -i "s/^Installed-Size:.*/Installed-Size: $(du -sk . | cut -f1)/" DEBIAN/control
    )
    dpkg-deb --root-owner-group -Zzstd -z6 -b "$pkg" "$file"
    for kind in native full; do cp "$file" "$kind/usr/share/prismos-flow3/debs/"; done
done
for kind in native full; do
    (cd "$kind/usr/share/prismos-flow3"; sha256sum debs/* remove *.py *.sh >SHA256SUMS)
    sed -i "s/^Version: .*/Version: 1.0+r1703/;s/^Installed-Size:.*/Installed-Size: $(du -sk "$kind/usr"|cut -f1)/" "$kind/DEBIAN/control"
    dpkg-deb --root-owner-group -Znone -b "$kind" "$out/prismos-flow3-${kind}_1.0+r1703_amd64.deb"
done
(cd "$out"; sha256sum prismos-flow3-*.deb >"$hashes")
cp "$prev"/prismos-kernel-payload_7.4.0-4_amd64.deb "$out/"
sed -i 's/+r1702$/+r1703/' base/DEBIAN/control
install -m755 "$here/flow3" base/usr/libexec/prismos/flow3
install -m755 "$here/review" base/usr/libexec/prismos/flow3-review
install -m644 /src/packages/prismos-base/files/notes.json base/usr/share/prismos/
(cd base; find usr -type f -print0 | sort -z | xargs -0 md5sum >DEBIAN/md5sums)
dpkg-deb --root-owner-group -b base "$out/prismos-base_0.1.42+prism2+r1703_all.deb"
