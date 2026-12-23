#!/bin/bash
set -euo pipefail
# Both Qt runtimes use the same XDG sound theme. Keep it in one native
# package so plasma-desktop's dependency and the file ownership stay intact.
test -s pkg/opt/prism68/share/sounds/ocean/index.theme
mkdir -p ocean/{DEBIAN,usr/share/{sounds,doc/ocean-sound-theme}}
mv pkg/opt/prism68/share/sounds/ocean ocean/usr/share/sounds/
cat >ocean/usr/share/doc/ocean-sound-theme/copyright <<'EOF'
Ocean Sound Theme from https://invent.kde.org/plasma/ocean-sound-theme
Copyright 2023-2026 Guilherme Marçal Silva <guimarcalsilva@gmail.com>
Licensed under CC BY-SA 4.0. See /usr/share/common-licenses/CC-BY-SA-4.0
and the individual .license files in /usr/share/sounds/ocean.
EOF
cat >ocean/DEBIAN/control <<EOF
Package: ocean-sound-theme
Version: 6.8.4-1+prism1
Architecture: all
Multi-Arch: foreign
Maintainer: Prism OS Developers <updates@sysvoid.com>
Installed-Size: $(du -sk ocean/usr | cut -f1)
Description: Ocean sound theme for Plasma
EOF
(cd ocean && find usr -type f -print0 | LC_ALL=C sort -z | xargs -0 md5sum >DEBIAN/md5sums)
dpkg-deb --root-owner-group -Zzstd -z2 --build ocean /out/ocean-sound-theme.deb
