#!/bin/bash
# Fetch before entering the offline repack container. Both build paths verify
# the same upstream source before running its Debian installation target.
set -euo pipefail
version=3.5.1
sha=6623ae659db9bbb53824cd1b35e906eb12717269f80df41ee8c3a28d8f830620
archive=$1/dkms-$version.tar.gz
if [[ ${2:-} == --fetch && ! -f $archive ]]; then
    python3 - "$archive" "$version" "$sha" <<'PY'
import hashlib, os, sys, tempfile, urllib.request
dest, version, expected = sys.argv[1:]
url = f"https://codeload.github.com/dkms-project/dkms/tar.gz/refs/tags/v{version}"
with urllib.request.urlopen(url, timeout=90) as response:
    data = response.read()
if hashlib.sha256(data).hexdigest() != expected:
    sys.exit("DKMS source checksum mismatch")
with tempfile.NamedTemporaryFile(dir=os.path.dirname(dest), delete=False) as f:
    f.write(data)
os.replace(f.name, dest)
PY
fi
printf '%s  %s\n' "$sha" "$archive" | sha256sum -c -
[[ $2 != --fetch ]] || exit 0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
tar -xzf "$archive" -C "$work" --strip-components=1
pkg=$work/pkg
make -C "$work" DESTDIR="$pkg" install-debian
install -Dm644 "$work/COPYING" "$pkg/usr/share/doc/dkms/copyright"
mv "$pkg/usr/share/zsh/site-functions" "$pkg/usr/share/zsh/vendor-completions"
gzip -n -9 "$pkg/usr/share/man/man8/dkms.8"
mkdir "$pkg/DEBIAN"
cat > "$pkg/DEBIAN/control" <<EOF
Package: dkms
Version: $version-1+prism1
Architecture: all
Multi-Arch: foreign
Section: kernel
Priority: optional
Maintainer: Prism OS <updates@sysvoid.com>
Homepage: https://github.com/dkms-project/dkms
Depends: kmod, dpkg-dev, make | build-essential, patch
Recommends: gcc | c-compiler, fakeroot, sudo
Installed-Size: $(du -ks "$pkg" | cut -f1)
Description: Dynamic Kernel Module Support for Prism OS
 Builds and signs external kernel modules when drivers or kernels change.
EOF
(
    cd "$pkg"
    find etc -type f -printf '/%p\n' | LC_ALL=C sort > DEBIAN/conffiles
    find usr -type f -print0 | LC_ALL=C sort -z | xargs -0 md5sum > DEBIAN/md5sums
)
export SOURCE_DATE_EPOCH=$(stat -c %Y "$work/Makefile")
dpkg-deb --root-owner-group -b "$pkg" "$2/"
