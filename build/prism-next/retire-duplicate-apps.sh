#!/bin/bash
# Image construction only. Never run from a package upgrade on an installed PC.
set -euo pipefail
[[ ${1:-} == --image-build && ! -d /run/systemd/system ]]
for app in /usr/bin/prismos-{screenshot,capture} /opt/prism68/bin/prismos-taskmanager; do
    test -x "$app"
done
for launcher in org.prismos.screenshot org.prismos.taskmanager; do
    test -s "/usr/share/applications/$launcher.desktop"
done
dpkg --compare-versions "$(dpkg-query -W -f='${Version}' prismos-settings)" ge 0.1.306
remove=()
for app in kde-spectacle plasma-systemmonitor; do
    if [[ $(dpkg-query -W -f='${db:Status-Status}' "$app" 2>/dev/null) == installed ]]; then
        remove+=("$app")
    fi
done
if ((${#remove[@]})); then
    dpkg --remove "${remove[@]}"
fi
dpkg --configure --pending
for id in org.kde.spectacle org.kde.plasma-systemmonitor; do
    test ! -e "/usr/share/prismos/applications/$id.desktop"
done
