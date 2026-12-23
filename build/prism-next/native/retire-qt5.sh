#!/bin/bash
# Final step in the offline native trial. Never run on a user's installation.
set -euo pipefail
cd /tmp/native
grep -Fxq 'Suites: beta' /etc/apt/sources.list.d/prismos.sources
test ! -d /run/systemd/system
test -x /usr/sbin/policy-rc.d
test ! -e /opt/prism68
mapfile -t remove <qt5.list
opts=(-o Dir::Etc::sourcelist=/dev/null -o Dir::Etc::sourceparts=/tmp/native/empty
      -o Dir::Etc::preferencesparts=/tmp/native/empty -o Dir::State::lists=/tmp/native/empty
      -o Dpkg::Options::=--force-confold)
install=(--solver 3.0 --no-install-recommends "${opts[@]}")
args=(./qt6/*.deb "${remove[@]/%/-}")
apt-get "${install[@]}" -s install "${args[@]}" >qt6.plan
diff -u qt5.list <(awk '/^Remv /{print $2}' qt6.plan | LC_ALL=C sort)
apt-get "${install[@]}" -y install "${args[@]}"
dpkg --configure --pending
apt-get "${opts[@]}" check
dpkg-query -W -f='${db:Status-Status} ${Package}\n' >packages
if grep -E '^installed (libqt5|qml-module-|qt5|qtwayland5|maliit-|libmaliit)' packages; then exit 1; fi
test -x /usr/bin/plasma-keyboard
test -s /usr/share/applications/org.kde.plasma.keyboard.desktop
test -x /usr/libexec/prismos/show-keyboard
test -z "$(dpkg-divert --list '*maliit*')"
for file in /usr/bin/{plasma-keyboard,prismos-settings,kvantummanager} /usr/lib/*/qt6/plugins/styles/libkvantum.so; do
    ldd -r "$file" >link.log 2>&1
    grep -q libQt6Core link.log
    if grep -E 'libQt5|not found|undefined symbol' link.log; then exit 1; fi
done
find /usr /opt -name 'libQt5*.so*' -print >qt5-files
test ! -s qt5-files
