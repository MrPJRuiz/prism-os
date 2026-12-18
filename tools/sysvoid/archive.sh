#!/bin/bash
# Run from the source root. Build one immutable, complete archive in a NEW directory.
set -euo pipefail
dest=${1:?pass a new archive directory}
suite=${2:?stable or beta}
[[ $suite == stable || $suite == beta ]]
debs=$(realpath "${3:-out/debs}")
source tools/sysvoid/signing.sh
python3 tools/sysvoid/policy.py | sed '${/^$/d;}' | cmp - packages/wildos-base/files/apt/00-sysvoid.pref
mkdir "$dest"
dest=$(realpath "$dest")
mkdir "$dest/pool"
# Only include the current source versions, never leftovers in the build directory.
python3 - "$debs" "$dest/pool" <<'PY'
import sys,re,shutil,pathlib
P=pathlib.Path
for path in sorted(P('packages').glob('*/debian/control')):
    version=path.with_name('changelog').read_text().split('(')[1].split(')')[0]
    assert '+sysvoid' in version, path
    for name in re.findall(r'^Package: (\S+)',path.read_text(),re.M):
        pkg,=P(sys.argv[1]).glob(f'{name}_{version}_*.deb')
        shutil.copyfile(pkg,P(sys.argv[2])/pkg.name)
PY
# Private signing material never enters the container or the archive.
sudo -n docker run --network none --rm --user "$(id -u):$(id -g)" -v "$dest:/archive" -w /archive wildos-builder bash -ec '
d=dists/$1
p=$d/main/binary-amd64
mkdir -p "$p"
apt-ftparchive packages pool > "$p/Packages"
test "$(grep -c "^Package:" "$p/Packages")" = "$(ls pool | wc -l)"
gzip -n -9c "$p/Packages" > "$p/Packages.gz"
apt-ftparchive -o APT::FTPArchive::Release::Origin="sysVoid OS" \
 -o APT::FTPArchive::Release::Label="sysVoid OS" -o APT::FTPArchive::Release::Suite="$1" \
 -o APT::FTPArchive::Release::Codename="$1" -o APT::FTPArchive::Release::Components=main \
 -o APT::FTPArchive::Release::Architectures=amd64 release "$d" > /tmp/release
sed "/^Date:/a Valid-Until: $(date -Ru -d +30days)" /tmp/release > "$d/Release"
' -- "$suite"
release="$dest/dists/$suite/Release"
sign --clearsign -o "${release%/*}/InRelease" "$release"
sign --detach-sign -o "$release.gpg" "$release"
gpg --batch --verify "${release%/*}/InRelease"
