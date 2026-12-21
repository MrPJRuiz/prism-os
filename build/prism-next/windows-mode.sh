#!/bin/bash
# Build matching host, launcher and optional Windows Mode packages.
set -euo pipefail
test -e /.dockerenv
cd /work
work=$(mktemp -d /work/winmode.XXXXXXXX)
for name in rdp winmode; do
    cp -r "/src/packages/prismos-$name" "$work/"
    (
        cd "$work/prismos-$name"
        find . -type f -exec chmod 0644 {} +
        chmod 0755 debian/rules
        DEB_BUILD_OPTIONS=parallel=6 CMAKE_BUILD_PARALLEL_LEVEL=6 dpkg-buildpackage -b -us -uc -d
    )
done
# Keep previous inputs separate so dpkg only sees one version.
mkdir -p "$work/previous"
for name in winmode run winmode-runtime; do
    for old in debs/prismos-"$name"_*.deb; do
        if [[ -f "$old" ]]; then mv "$old" "$work/previous/"; fi
    done
    cp "$work"/prismos-"$name"_*.deb debs/
done
host=(debs/prismos-winmode_*.deb)
dpkg-deb -R "${host[0]}" "$work/host"
dir="$work/host/usr/share/prismos/winmode/runtime"
mkdir -p "$dir"
for name in winmode-runtime rdp; do
    install -m644 "$work"/prismos-"$name"_*.deb "$dir/prismos-$name.deb"
done
(cd "$work/host"; find . -type f ! -path './DEBIAN/*' -printf '%P\0' | sort -z | xargs -0 md5sum >DEBIAN/md5sums)
sed -i "s/^Installed-Size:.*/Installed-Size: $(du -sk "$work/host" | cut -f1)/" "$work/host/DEBIAN/control"
dpkg-deb --root-owner-group -Zzstd -z3 -b "$work/host" "${host[0]}"
