#!/bin/bash
# Run in a disposable offline container with the sysvoid3 squashfs at /test/prev.img.
set -euo pipefail
test -f /.dockerenv
unsquashfs -no-progress -processors 4 -d /trial /test/prev.img
cd /trial
mkdir -p srv tmp/test-apt
cp -r /archive srv/sysvoid
printf "#!/bin/sh\nexit 101\n" >usr/sbin/policy-rc.d
chmod 755 usr/sbin/policy-rc.d
touch dev/null
export DEBIAN_FRONTEND=noninteractive
feed=etc/apt/sources.list.d/sysvoid.sources
grep -Fxq 'URIs: https://www.sysvoid.com/updates' "$feed"
channel=${CHANNEL:-stable}
[[ "$channel" == stable || "$channel" == beta ]]
sed -i "s/^Suites: .*/Suites: $channel/" "$feed"
sed 's|^URIs: .*|URIs: file:/srv/sysvoid|' "$feed" >tmp/test-apt/sysvoid.sources
sed 's|^URIs: .*|URIs: https://updates.sysvoid.com|' "$feed" > /tmp/expected
opts=(-o Dir::Etc::sourcelist=/dev/null -o Dir::Etc::sourceparts=/tmp/test-apt)
chroot . apt-get "${opts[@]}" update --error-on=any
chroot . apt-get "${opts[@]}" --no-remove -y upgrade </dev/null
chroot . apt-get "${opts[@]}" check
test -z "$(chroot . dpkg --audit)"
cmp "$feed" /tmp/expected
cat "$feed"
echo PASS
