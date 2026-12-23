#!/bin/bash
set -euo pipefail
here=$(dirname "$(realpath "$0")")
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
dpkg-deb -x "$1" "$tmp"
cmp "$here/prismos-native-upgrade" "$tmp/usr/bin/prismos-native-upgrade"
cmp "$here/prismos-native-upgrade.service" "$tmp/usr/lib/systemd/system/prismos-native-upgrade.service"
cd "$tmp/usr/share/prismos-native"
grep -vE ' debs/(calamares|prismos-live)_' "$here/archives.sha256" >"$tmp/expected"
diff -u "$tmp/expected" <(grep -E '  (debs/|remove$)' SHA256SUMS)
diff -u <(awk '/  debs\// {print $2}' "$tmp/expected"|sort) <(find debs -type f|sort)
for f in "$here"/{transaction.sh,remove} "$here/../refresh"/{runtime-check.sh,retire-drkonqi-links.sh,check-installed.py} /src/tools/check-plasma63-retirement.py;do
    cmp "$f" "${f##*/}"
done
sha256sum --quiet -c SHA256SUMS
