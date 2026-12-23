#!/bin/bash
# One authenticated APT envelope for the reviewed, multiarch RC6 transaction.
# Do not put testing or unstable libraries in the regular package candidate set.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
src=$(realpath "$1")
out=$(realpath -m "$2")
build=${3:?build}
[[ $build =~ ^[0-9]+$ ]]
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
data=$work/usr/share/prismos-native
unit=$work/usr/lib/systemd/system
mkdir -p "$work/DEBIAN" "$unit/system-update.target.wants" "$data/debs" "$out"
install -Dm755 "$here/prismos-native-upgrade" "$work/usr/bin/prismos-native-upgrade"
install -m644 "$here/prismos-native-upgrade.service" "$unit/"
ln -s ../prismos-native-upgrade.service "$unit/system-update.target.wants/"
install -m644 "$here"/{remove,transaction.sh} "$here/../refresh"/{runtime-check.sh,check-installed.py,retire-drkonqi-links.sh} /src/tools/check-plasma63-retirement.py "$data/"
cd "$data"
while read -r hash file; do
    [[ $file == remove ]] && continue
    [[ $file =~ ^debs/[a-z0-9.+-]+_(amd64|i386|all)\.deb$ ]]
    case "$file" in debs/calamares_*|debs/prismos-live_*) continue ;; esac
    install -m644 "$src/$file" "$file"
done <"$here/archives.sha256"
grep -vE ' debs/(calamares|prismos-live)_' "$here/archives.sha256" >SHA256SUMS
sha256sum --quiet -c SHA256SUMS
sha256sum *.sh *.py >>SHA256SUMS
base=$(dpkg-deb -f debs/prismos-base_all.deb Version)
[[ $base == *+r"$build" ]]
install -m644 debs/prismos-base_all.deb "$out/prismos-base_${base}_all.deb"
cat >"$work/DEBIAN/control" <<EOF
Package: prismos-native-transition
Version: 1.0+r$build
Architecture: amd64
Section: admin
Priority: optional
Maintainer: Prism OS Developers <updates@sysvoid.com>
Depends: prismos-recovery, apt (>= 3.0), python3, systemd
Installed-Size: $(du -sk "$work/usr" | cut -f1)
Description: Offline Prism OS RC6 Beta upgrade to native Plasma
 Run sudo prismos-native-upgrade review on an installed Beta system.
 Review the proposed removals and schedule the upgrade before restarting.
EOF
dpkg-deb --root-owner-group -Znone -b "$work" "$out/prismos-native-transition_1.0+r${build}_amd64.deb"
