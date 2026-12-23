#!/bin/bash
# Run inside the offline native Beta trial after the Plasma transition.
set -euo pipefail
cd /tmp/native
grep -Fxq 'Suites: beta' /etc/apt/sources.list.d/prismos.sources
test ! -e /opt/prism68
test ! -d /run/systemd/system
test -x /usr/sbin/policy-rc.d

# Only replace the unmodified Debian Office baseline. A build with the
# Prism Office patch set needs a matching rebuild before it can move.
[[ $(dpkg-query -W -f='${Version}' libreoffice-core) == 4:26.8.3.1-3~bpo13+1 ]]
for exe in chromium prismos-screenshot prismos-capture prismos-taskmanager; do
    test -x "/usr/bin/$exe"
done
for id in chromium org.prismos.screenshot org.prismos.taskmanager; do
    test -s "/usr/share/applications/$id.desktop"
done
grep -Fxq 'BrowserApplication=chromium.desktop' /etc/xdg/kdeglobals
dpkg --compare-versions "$(dpkg-query -W -f='${Version}' prismos-settings)" ge 0.1.306
inventory() {
    dpkg-query -W -f='${db:Status-Status} ${Package} ${Version} ${Architecture}\n' |
        awk '$1=="installed" && ($4=="i386" || $2~/^prism/)' | sort
}
inventory >preserve
mapfile -t remove <remove.list
opts=(--solver 3.0 -o Dir::Etc::sourcelist=/dev/null -o Dir::Etc::sourceparts=/tmp/native/empty
      -o Dir::Etc::preferencesparts=/tmp/native/empty -o Dir::State::lists=/tmp/native/empty
      -o Dpkg::Options::=--force-confold --no-install-recommends)
args=(./updates/*.deb "${remove[@]/%/-}")
apt-get "${opts[@]}" -s install "${args[@]}" >updates.plan
diff -u remove.list <(awk '/^Remv /{print $2}' updates.plan | sort)
apt-get "${opts[@]}" -y install "${args[@]}"
dpkg --configure --pending
# These older ABIs lose their final reverse dependencies during the upgrade.
# dpkg refuses removal if an image still depends on any of them.
dpkg --remove libgpgmepp6t64 libimath-3-1-29t64 libopenexr-3-1-30 librav1e0.7 \
    libraw23t64 libspatialaudio0t64 libunibreak6 libvidstab1.1 libzxing3
dpkg --configure --pending
inventory >preserved
diff -u preserve preserved
# Replace only clients already present in this image. Windows mode can be optional.
clients=()
for name in videos remote rdp; do
    if [[ $(dpkg-query -W -f='${db:Status-Status}' "prismos-$name" 2>/dev/null) == installed ]]; then
        clients+=(./clients/prismos-"$name"_*.deb)
    fi
done
apt-get "${opts[@]}" --no-remove -y install "${clients[@]}"
for name in videos remote; do
    [[ $(dpkg-query -W -f='${Version}' "prismos-$name") == *+plasma684.1 ]]
    ldd -r "/usr/bin/prismos-$name" >"$name.link" 2>&1
    if grep -E 'not found|undefined symbol' "$name.link"; then exit 1; fi
done
for pkg in libfreerdp{,-server,-client}3-3 libwinpr3-3; do
    [[ $(dpkg-query -W -f='${Version}' "$pkg") == 3.34.1+dfsg-2+prismos1 ]]
done
for id in brave-browser org.kde.spectacle org.kde.plasma-systemmonitor; do
    test ! -e "/usr/share/prismos/applications/$id.desktop"
done
for exe in kate kwrite gwenview okular keepassxc ffmpeg pdftotext soffice; do
    test -x "/usr/bin/$exe"
done
