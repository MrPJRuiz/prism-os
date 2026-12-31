#!/bin/bash
# Run in a clean builder directory after staging and testing Still Light.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
out=/out/beta-1704/build
root=${PRISM_STILL_ROOT:-/still/root}
test -f "$root/etc/prismos/single-boot"
prev=/out/beta-1703/build
mkdir -p "$out"
mkdir base
dpkg-deb -R /out/beta-1703/build/prismos-base_*+r1703_all.deb base
hashes=$PWD/base/usr/share/prismos/flow3/hashes
(cd "$prev"; sha256sum -c "$hashes")
python3 /src/build/iso/beta/check-still-light.py "$root"
for kind in native full; do
    dpkg-deb -R "$prev/prismos-flow3-${kind}_1.0+r1703_amd64.deb" "$kind"
    (cd "$kind/usr/share/prismos-flow3"; sha256sum --quiet -c SHA256SUMS)
done
for pkg in prismos-{branding,shell,settings,report,proton,recovery}; do
    files=(native/usr/share/prismos-flow3/debs/"${pkg}_"*.deb)
    file=${files[0]##*/}
    cmp "${files[0]}" "full/usr/share/prismos-flow3/debs/$file"
    dpkg-deb -R "${files[0]}" "$pkg"
    (
        cd "$pkg"
        copy() { (cd "$root"; cp -a --parents "$@" "$OLDPWD/"); }
        case $pkg in
        prismos-branding)
            copy etc/xdg/prismosrc etc/skel/.config/prismosrc \
                usr/share/prismos/{still-light/discord.svg,lock-ui/LightGlass.qml} \
                usr/share/applications/{org.prismos.discordweb,org.sysvoid.PrismSteam}.desktop \
                usr/libexec/prismos/{prism-steam,security-status} \
                usr/share/plasma/look-and-feel/org.prismos.desktop/contents/layouts \
                usr/share/plasma/plasmoids/org.prismos.{sky,start,tasks/contents/config/main.xml} ;;
        prismos-shell) copy usr/share/plasma/shells/org.kde.plasma.desktop/contents/views/Panel.qml ;;
        prismos-settings)
            copy usr/bin/prismos-settings usr/libexec/prismos/{anticheat-check,driver-key,settings-graphics-driver,settings-wifi-driver} \
                usr/lib/systemd/system/prismos-driver-key.service ;;
        prismos-report) copy usr/bin/prismos-report ;;
        prismos-proton) copy usr/bin/prismos-proton ;;
        prismos-recovery) copy usr/lib/prismos/grub.d/15_prismos_recovery ;;
        esac
        sed -Ei 's/\+flow3\+r17[0-9]{2}$/+flow3+r1704/' DEBIAN/control
        grep -q '^Version: .*+flow3+r1704$' DEBIAN/control
        find . -type f ! -path './DEBIAN/*' ! -path './etc/*' -printf '%P\0' | sort -z | xargs -0 md5sum >DEBIAN/md5sums
        sed -i "s/^Installed-Size:.*/Installed-Size: $(du -sk . | cut -f1)/" DEBIAN/control
    )
    dpkg-deb --root-owner-group -Zzstd -z6 -b "$pkg" "$file"
    for kind in native full; do cp "$file" "$kind/usr/share/prismos-flow3/debs/"; done
done
for kind in native full; do
    (cd "$kind/usr/share/prismos-flow3"; sha256sum debs/* remove *.py *.sh >SHA256SUMS)
    sed -i "s/^Version: .*/Version: 1.0+r1704/;s/^Installed-Size:.*/Installed-Size: $(du -sk "$kind/usr"|cut -f1)/" "$kind/DEBIAN/control"
    dpkg-deb --root-owner-group -Znone -b "$kind" "$out/prismos-flow3-${kind}_1.0+r1704_amd64.deb"
done
(cd "$out"; sha256sum prismos-flow3-*.deb >"$hashes")
cp "$prev"/prismos-kernel-payload_7.4.0-4_amd64.deb "$out/"
sed -i 's/+r1703$/+r1704/' base/DEBIAN/control
install -m755 "$root"/usr/libexec/prismos/{prism-efi,prism-mok-retire} base/usr/libexec/prismos/
install -m755 "$root/usr/sbin/prism-enroll" base/usr/sbin/
install -m755 "$root"/usr/lib/prismos/grub.d/{10_prismos,single-boot} base/usr/lib/prismos/grub.d/
install -m755 "$here/flow3" base/usr/libexec/prismos/flow3
install -m755 "$here/review" base/usr/libexec/prismos/flow3-review
install -m644 /src/packages/prismos-base/files/notes.json base/usr/share/prismos/
(cd base; find usr -type f -print0 | sort -z | xargs -0 md5sum >DEBIAN/md5sums)
dpkg-deb --root-owner-group -b base "$out/prismos-base_0.1.42+prism2+r1704_all.deb"
