#!/bin/bash
# Build the Qt Wayland clients against the system Qt and the new media stack.
set -euo pipefail
repo=$(realpath "$(dirname "$0")/../../..")
mkdir "${1:?new build directory}"
cd "$1"
export QT_QPA_PLATFORM=offscreen
modules=(videos remote rdp)
revision=1
if [[ ${2:-} == --freerdp335 ]]; then
    [[ $(pkg-config --modversion freerdp3) == 3.35.0* ]]
    modules=(rdp remote)
    revision=2
fi
for name in "${modules[@]}"; do
    cp -r "$repo/packages/prismos-$name" .
    (
        cd "prismos-$name"
        if [[ $name == remote ]]; then
            mkdir rdp-engine
            cp -r "$repo/packages/prismos-rdp"/{engine.cmake,src} rdp-engine/
        fi
        if [[ $name != videos ]]; then
            sed -i '/^find_package(Qt6 /a find_package(Qt6 REQUIRED COMPONENTS GuiPrivate)' CMakeLists.txt
        fi
        find . -type f -exec chmod 0644 {} +
        chmod 755 debian/rules
        version=$(dpkg-parsechangelog -SVersion)
        printf 'prismos-%s (%s+plasma684.%s) experimental; urgency=medium\n\n  * Rebuild for the system Wayland and media libraries.\n\n -- Prism OS Developers <updates@sysvoid.com>  %s\n\n' \
            "$name" "$version" "$revision" "$(dpkg-parsechangelog -SDate)" >debian/changelog.new
        cat debian/changelog >>debian/changelog.new
        mv debian/changelog.new debian/changelog
        dpkg-buildpackage -b -us -uc -J"${JOBS:-8}"
    ) >"$name.log" 2>&1 || { tail -15 "$name.log"; exit 1; }
done
