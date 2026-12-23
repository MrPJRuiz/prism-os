#!/bin/bash
# Use a clean SDK with the same Qt and AppStream as the target.
set -euo pipefail
out=$(realpath -m "${1:?new output directory}")
mkdir "$out"
cd "$out"
[[ $(dpkg-query -W -f='${Version}' qt6-base-dev) == 6.11.2+* ]]
[[ $(dpkg-query -W -f='${Version}' libappstreamqt-dev) == 1.2.4-* ]]
for name in store welcome cooler desktop-view installer; do
    cp -r "/src/packages/prismos-$name" .
    (
        cd "prismos-$name"
        find . -type f -exec chmod 0644 {} +
        chmod +x debian/rules
        sed -i '1s/)/+plasma684.1)/' debian/changelog
        dpkg-buildpackage -b -us -uc -J"${JOBS:-6}"
    ) >"$name.log" 2>&1 || { tail -15 "$name.log"; exit 1; }
done
