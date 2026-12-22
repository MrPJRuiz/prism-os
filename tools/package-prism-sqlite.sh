#!/bin/bash
# Run inside the disposable Debian builder, in the directory of rebuilt debs.
set -euo pipefail
: "${PRISMOS_PACKAGES_CHANNEL:?}"
[[ $PRISMOS_PACKAGES_CHANNEL =~ ^(beta|stable)$ ]]
dest=$(realpath "${1:?output directory}")
version=3.55.0-1~prismos1
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
pkg=$work/package
repo=$pkg/usr/share/prismos/sqlite-beta
mkdir -p "$repo" "$pkg/DEBIAN" "$pkg/usr/bin" "$pkg/etc/apt/sources.list.d"
for arch in amd64 i386; do
    for name in libsqlite3-0 libsqlite3-dev sqlite3 libsqlite3-ext-csv libsqlite3-ext-icu; do
        deb="${name}_${version}_${arch}.deb"
        [[ $(dpkg-deb -f "$deb" Architecture) == "$arch" ]]
        cp "$deb" "$repo/"
    done
    # Debian's shell may embed SQLite. Also run an explicitly linked client.
    root=$work/$arch
    dpkg-deb -x "libsqlite3-0_${version}_${arch}.deb" "$root"
    dpkg-deb -x "sqlite3_${version}_${arch}.deb" "$root"
    lib=$(dirname "$(find "$root" -name libsqlite3.so.0 -print -quit)")
    flags=()
    if [[ $arch == i386 ]]; then flags=(-m32); fi
    gcc "${flags[@]}" -o "$root/check" -x c - -L"$lib" -l:libsqlite3.so.0 <<'C'
#include <sqlite3.h>
#include <string.h>
int main(void) {
    sqlite3 *db = NULL;
    if (strcmp(sqlite3_libversion(),"3.55.0") || sqlite3_open(":memory:",&db)) return 1;
    int rc = sqlite3_exec(db, "CREATE VIRTUAL TABLE t USING fts5(body);"
        "CREATE TABLE a(v);INSERT INTO a VALUES(1);DELETE FROM a LIMIT 1;",0,0,0);
    sqlite3_close(db);
    return rc;
}
C
    LD_LIBRARY_PATH="$lib" "$root/check"
    output=$(LD_LIBRARY_PATH="$lib" "$root/usr/bin/sqlite3" -bail "$root/test.db" <<'SQL'
SELECT sqlite_version();
PRAGMA journal_mode=WAL;
PRAGMA synchronous=FULL;
CREATE VIRTUAL TABLE search USING fts5(body);
CREATE VIRTUAL TABLE geo USING rtree(id,lo,hi);
CREATE TABLE test(x);
INSERT INTO test VALUES(1),(2);
DELETE FROM test WHERE x=1;
SELECT count(*) FROM test;
PRAGMA integrity_check;
SQL
)
    [[ "$output" == $'3.55.0\nwal\n1\nok' ]]
done
# Offer matching i386 and -dev packages even without an online archive.
# Only this root-owned file source trusts the temporary archive signing key.
export GNUPGHOME=$work/key
mkdir -m700 "$GNUPGHOME"
gpg --batch --pinentry-mode loopback --passphrase '' --quick-generate-key 'Prism OS SQLite local archive' ed25519 sign 0
gpg --export >"$repo/archive.gpg"
(
    cd "$repo"
    apt-ftparchive packages . >Packages
    apt-ftparchive release . >"$work/Release"
    gpg --batch --clearsign -o InRelease "$work/Release"
    gpgv --keyring "$repo/archive.gpg" InRelease
)
cat >"$pkg/etc/apt/sources.list.d/prism-sqlite-beta.sources" <<'SOURCE'
Types: deb
URIs: file:/usr/share/prismos/sqlite-beta/
Suites: ./
Architectures: amd64 i386
Signed-By: /usr/share/prismos/sqlite-beta/archive.gpg
SOURCE
ln -s sqlite3 "$pkg/usr/bin/prism-sqlite3"
cat >"$pkg/DEBIAN/control" <<CONTROL
Package: prismos-sqlite
Version: $version
Architecture: amd64
Maintainer: Prism OS Developers <updates@sysvoid.com>
Depends: libsqlite3-0 (>= 3.55.0), sqlite3 (>= 3.55.0)
Description: Prism OS SQLite multiarch package source and CLI alias
CONTROL
dpkg-deb --root-owner-group --build "$pkg" "$dest/prismos-sqlite_${version}_amd64.deb"
cp "$repo"/*.deb "$dest/"
