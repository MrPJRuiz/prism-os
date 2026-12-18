#!/bin/bash
# Network-disabled build rehearsal. Release binaries come from the reviewed ISO build.
set -euo pipefail
cd /tmp
tar xf -
find packages -path '*/i18n/*.ts' -exec sed -i 's/Wild OS/sysVoid OS/g' {} +
cp -r branding/logo packages/wildos-installer/logo
cp -r branding packages/wildos-branding/branding
mkdir -p packages/wildos-remote/rdp-engine
cp -r packages/wildos-rdp/{engine.cmake,src} packages/wildos-remote/rdp-engine/
find packages -type f -exec chmod 0644 {} +
chmod 0755 packages/*/debian/rules
for name in "$@"; do
    (cd "packages/$name"; dpkg-buildpackage -us -uc -b -d -tc)
done
