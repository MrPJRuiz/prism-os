#!/bin/bash
# For installed Prism OS 0.2 RC4 only. Check this file against an independent
# trusted copy before running it as root. Preserve the selected channel.
set -euo pipefail
[[ $EUID == 0 ]] || { echo 'Run with sudo.' >&2; exit 1; }
grep -qx 'ID=prismos' /etc/os-release
grep -qx 'VERSION_ID="0.2"' /etc/os-release
[[ ! -e /run/initramfs/live/LiveOS/squashfs.img ]]
# RC4 uses the original package namespace. Resolve it from dpkg rather than
# assuming that a current image's package IDs also apply to older releases.
mapfile -t owners < <(dpkg-query -S '/etc/apt/sources.list.d/*.sources' |
    sed -nE 's|^([a-z0-9]+)-base: /etc/apt/sources.list.d/\1\.sources$|\1|p')
[[ ${#owners[@]} == 1 ]] || { echo 'Expected one RC4 archive owner.' >&2; exit 1; }
prefix=${owners[0]}
src=/etc/apt/sources.list.d/$prefix.sources
key=/usr/share/keyrings/prism-archive.asc
suite=$(awk '/^Suites:/ {print $2}' "$src")
[[ $suite == stable || $suite == beta ]]
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cat >"$tmp/expected" <<EOF
# Settings changes the suite between stable and beta.
Types: deb
URIs: https://updates.sysvoid.com
Suites: $suite
Components: main
Architectures: amd64
Signed-By: /usr/share/keyrings/sysvoid-archive.asc
EOF
sed 's|updates.sysvoid.com$|updates.sysvoid.com/prism|;s|sysvoid-archive.asc|prism-archive.asc|' "$tmp/expected" >"$tmp/new"
if ! cmp -s "$src" "$tmp/new"; then
    cmp -s "$src" "$tmp/expected" || { echo 'Custom archive configuration. Leaving it unchanged.' >&2; exit 1; }
    [[ $(dpkg-query -W -f='${Version}' "$prefix-base") == 0.1.37 ]]
    install -m600 "$src" /var/backups/prism-rc4.sources
fi
curl --proto '=https' --proto-redir '=https' -fsSL https://updates.sysvoid.com/prism/prism-archive.asc -o "$tmp/key"
echo "7a837bc4443a313222ce1961517eb3f9cdb87f332f87e020225e4d2c987613f8  $tmp/key" | sha256sum -c -
install -m644 "$tmp/key" "$key"
install -m644 "$tmp/new" "$src"
opts=(-o Dir::Etc::sourcelist="$src" -o Dir::Etc::sourceparts=-)
apt-get "${opts[@]}" update --error-on=any
apt-get "${opts[@]}" --no-remove -o Dpkg::Options::=--force-confold install --only-upgrade "$prefix-base" "$prefix-settings" "$prefix-recovery"
cmp "$tmp/new" "$src"
apt-get check
