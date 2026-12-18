#!/bin/bash
# Disposable container with the previous ISO's squashfs and a signed feed.
set -eu
test -f /.dockerenv && test -f /test/prev.img
unsquashfs -no-progress -processors 4 -d /trial /test/prev.img
cd /trial
mkdir -p srv
cp -r /archive srv/sysvoid
cp /src/packages/wildos-base/files/apt/sysvoid-archive.asc usr/share/keyrings/
cp /src/packages/wildos-base/files/apt/00-sysvoid.pref etc/apt/preferences.d/
mkdir /trial/tmp/test-apt
channel=${CHANNEL:-stable}
[[ $channel == stable || $channel == beta ]]
sed "s|^URIs: .*|URIs: file:/srv/sysvoid|" /src/packages/wildos-base/files/apt/sysvoid.sources >tmp/test-apt/sysvoid.sources
sed -i "s/^Suites: .*/Suites: $channel/" tmp/test-apt/sysvoid.sources
printf "#!/bin/sh\nexit 101\n" >usr/sbin/policy-rc.d
chmod 755 usr/sbin/policy-rc.d
touch dev/null
export DEBIAN_FRONTEND=noninteractive
opts=(-o Dir::Etc::sourcelist=/dev/null -o Dir::Etc::sourceparts=/tmp/test-apt)
chroot . apt-get "${opts[@]}" update --error-on=any
chroot . apt-get "${opts[@]}" -y --no-remove upgrade
chroot . apt-get "${opts[@]}" check
test -z "$(chroot . dpkg --audit)"
chroot . dpkg-query -W wildos-base wildos-shell wildos-settings wildos-branding
grep -Fxq "URIs: https://updates.sysvoid.com" etc/apt/sources.list.d/sysvoid.sources
for f in /src/branding/wallpaper/sysvoid/*.png; do test "$(magick identify -format "%wx%h:%#" "$f")" = "$(magick identify -format "%wx%h:%#" "usr/share/wildos/daylight/$(basename "$f")")"; done
echo PASS
