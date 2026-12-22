#!/bin/bash
# Run only in a fresh disposable prismos-builder. The two architectures must
# carry precisely the same version for Debian Multi-Arch: same.
set -euo pipefail
[[ ${PRISMOS_PACKAGES_CHANNEL:-} =~ ^(beta|stable)$ && -e /.dockerenv ]]
dest=$(realpath "${1:?output directory}")
tools=$(dirname "$(realpath "$0")")
mkdir /sql
cd /sql
dpkg --add-architecture i386
apt-get update
export DEBIAN_FRONTEND=noninteractive
apt-get install --no-remove -y binutils-i686-linux-gnu tcl8.6-dev tcl9.0-dev libtommath-dev chrpath lynx libicu-dev gcc-multilib libc6-dev:i386 libreadline-dev:i386 zlib1g-dev:i386 libicu-dev:i386 tcl8.6-dev:i386 tcl9.0-dev:i386 libtommath-dev:i386 libreadline-dev
# Digests from Debian's signed Sources index. No sid binaries or repos.
cat >SHA256SUMS <<'EOF'
520954ee964b427c3443e11b7f78053dd45589731672d94217b37f3f0199f4c4  sqlite3_3.55.0-1.dsc
3e2dcb4472f49f0407e93cbfe2854972e5f8d261ac1923dfec18024388542e93  sqlite3_3.55.0-1.debian.tar.xz
5a39b6f439c3cc4ab0e850522c189e8d71825c5cd8436f650c66d3dadd3a483a  sqlite3_3.55.0.orig-www.tar.xz
6d39ea6d031ff37fbc48a1bd3e589f046b745700db0b806b4cf04f2231179f00  sqlite3_3.55.0.orig.tar.xz
EOF
while read -r digest file; do
    /usr/lib/apt/apt-helper download-file "https://deb.debian.org/debian/pool/main/s/sqlite3/$file" "$file" "SHA256:$digest"
done <SHA256SUMS
sha256sum -c SHA256SUMS
dpkg-source -x sqlite3_3.55.0-1.dsc
cd sqlite3-3.55.0
sed -i 's/tcl9.1-dev/tcl9.0-dev/;s/, pkgconf,/, pkgconf:native,/' debian/control
sed -i 's/TCLV_SECONDARY = 9.1/TCLV_SECONDARY = 9.0/' debian/rules
sed -i '1i sqlite3 (3.55.0-1~prismos1) trixie; urgency=medium\n\n  * Rebuild for Prism OS with trixie Tcl 9.0 and 8.6.\n\n -- Prism OS Developers <updates@sysvoid.com>  Tue, 22 Dec 2026 14:51:00 +0000\n' debian/changelog
cp -a . ../i386
dpkg-buildpackage -B -us -uc -J6
(
    cd ../i386
    mkdir -p /sql/bin
    printf '#!/bin/sh\nexec gcc -m32 "$@"\n' >/sql/bin/i686-linux-gnu-gcc
    chmod +x /sql/bin/i686-linux-gnu-gcc
    export PATH=/sql/bin:$PATH CC=i686-linux-gnu-gcc PKG_CONFIG=pkg-config PKG_CONFIG_LIBDIR=/usr/lib/i386-linux-gnu/pkgconfig:/usr/share/pkgconfig
    export DEB_BUILD_OPTIONS=parallel=6
    dpkg-buildpackage -B -ai386 -us -uc -J6
)
cd /sql
bash "$tools/package-prism-sqlite.sh" "$dest"
