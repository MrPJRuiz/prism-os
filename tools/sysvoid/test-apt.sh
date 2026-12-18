#!/bin/bash
# Inside a disposable Debian builder only. No external package sources.
set -euo pipefail
test -f /.dockerenv && test -f /test/previous.status
cp /test/previous.status /var/lib/dpkg/status
mkdir -p /tmp/{sources,preferences}
cat >/etc/apt/apt.conf.d/99sysvoid-test <<'CONF'
Dir::Etc::sourcelist "/dev/null";
Dir::Etc::sourceparts "/tmp/sources";
Dir::Etc::preferencesparts "/tmp/preferences";
APT::Update::Error-Mode "any";
CONF
cp /src/packages/wildos-base/files/apt/*.pref /tmp/preferences/
cp /src/packages/wildos-base/files/apt/sysvoid-archive.asc /usr/share/keyrings/
cp /src/packages/wildos-base/files/apt/sysvoid.sources /tmp/sources/
sed -i "s|^URIs: .*|URIs: https://updates.sysvoid.com|" /tmp/sources/sysvoid.sources
channel=${CHANNEL:-stable}
[[ $channel == stable || $channel == beta ]]
sed -i "s/^Suites: .*/Suites: $channel/" /tmp/sources/sysvoid.sources
if [[ ${1:-} != online ]]; then
    sed -i 's|^URIs: .*|URIs: file:/archive|' /tmp/sources/sysvoid.sources
    mkdir -p /tmp/mock
    cd /tmp/mock
    python3 - <<'PY'
import os
from pathlib import Path
import re
for name in re.findall(r'^Package: (.+)',Path("/archive/dists",os.getenv("CHANNEL","stable"),"main/binary-amd64/Packages").read_text(),re.M)+['upstream-example']:
 for v in ('0.0.1','999.0'):
    with open('Packages','a') as f:
        print(f'Package: {name}\nArchitecture: amd64\nVersion: {v}\nFilename: {name}.deb\nDescription: Policy test\n',file=f)
PY
    apt-ftparchive -o APT::FTPArchive::Release::Origin="Wild OS" release . >/tmp/release
    cp /tmp/release Release
    echo '127.0.0.1 deb.wildos.io' >> /etc/hosts
    python3 -m http.server 8099 -b 127.0.0.1 >/tmp/http.log 2>&1 &
    sleep .4
    # Only this synthetic, loopback source in a network-isolated test has no key.
    echo 'deb [trusted=yes] http://deb.wildos.io:8099 ./' >/tmp/sources/mock.list
fi
apt-get update -qq
apt-cache policy wildos-branding wildos-base upstream-example
if [[ ${1:-} != online ]]; then
    apt-cache policy $(awk '/^Package:/{print $2}' /archive/dists/$channel/main/binary-amd64/Packages) >/tmp/policy
    test "$(grep -Ec ' (999.0|0.0.1) -1$' /tmp/policy)" -eq 114
    apt-cache policy upstream-example | grep 'Candidate: 999.0' >/dev/null
fi
apt-get -s --no-remove upgrade >/tmp/plan
grep -E 'upgraded,|^Inst wildos-' /tmp/plan
grep -q "^Inst wildos-base .*sysvoid" /tmp/plan
! grep -Eq '^Inst .*999\.0|^Remv ' /tmp/plan || exit 1
if [[ ${1:-} == online ]]; then
    cd /tmp
    apt-get download wildos-base wildos-branding
    sha256sum *.deb
fi
