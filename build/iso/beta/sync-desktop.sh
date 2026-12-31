#!/bin/bash
# Use the same reviewed native desktop packages as the Beta channel. Never
# import the legacy migration's removal plan into an installer image.
set -euo pipefail
revision=1701
if grep -qx 'Suites: beta' root/etc/apt/sources.list.d/prismos.sources; then revision=1703; fi
release=${PRISM_BETA_PACKAGES:-/out/beta-$revision/build}
base_dir=/out/beta-$revision/build
if compgen -G "$release/prismos-base_*+r${revision}_all.deb" >/dev/null; then base_dir=$release; fi
base=("${PRISM_BASE_PACKAGES:-$base_dir}"/prismos-base_*+r${revision}_all.deb)
bundle=prismos-flow3-native_1.0+r${revision}_amd64.deb
test "${#base[@]}" = 1
test "$(dpkg-deb -f "${base[0]}" Package)" = prismos-base
dpkg-deb --fsys-tarfile "${base[0]}" | tar -xOf - ./usr/share/prismos/flow3/hashes |
    grep -F "  $bundle" | (cd "$release"; sha256sum -c -)
work=$(mktemp -d root/run/beta.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
dpkg-deb -x "$release/$bundle" "$work"
data=$work/usr/share/prismos-flow3
(cd "$data"; sha256sum -c SHA256SUMS)
cp "${base[0]}" "$data/debs/"
args=()
for file in "$data"/debs/{prismos-*,plasma-workspace_amd64}.deb; do
    pkg=$(dpkg-deb -f "$file" Package)
    # Skip optional software absent from the live image.
    if [[ $(dpkg-query --admindir="$PWD/root/var/lib/dpkg" -W -f='${db:Status-Status}' "$pkg" 2>/dev/null) == installed ]]; then
        args+=("${file#root}")
    fi
done
mkdir "$work/sources"
touch "$work/empty.list"
unshare --net -- chroot root env DEBIAN_FRONTEND=noninteractive apt-get -y --no-remove \
    -o Dpkg::Use-Pty=0 -o Dir::Etc::sourcelist="/${work#root/}/empty.list" -o Dir::Etc::sourceparts="/${work#root/}/sources" \
    -o Dpkg::Options::=--force-confold --no-install-recommends install "${args[@]}"
touch root/run/prism-image-build
unshare --net -- chroot root /usr/libexec/prismos/settings-anticheat image-defaults
rm root/run/prism-image-build
