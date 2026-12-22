#!/bin/bash
# Build in a clean trixie workspace with build-essential, unzip, openssl,
# tcl8.6, curl and zlib1g-dev. Pass an already downloaded source zip if offline.
set -euo pipefail
[ "${PRISMOS_PACKAGES_CHANNEL:-}" = beta ] || { echo "Beta only" >&2; exit 1; }
[ "$(dpkg --print-architecture)" = amd64 ] || exit 1
dest=$PWD
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
if [ "$#" = 1 ]; then
    cp "$1" "$work/src.zip"
else
    curl -fLSs https://www.sqlite.org/2026/sqlite-src-3550000.zip -o "$work/src.zip"
fi
cd "$work"
[ "$(openssl dgst -sha3-256 -r src.zip | cut -d' ' -f1)" = 1f452f4ec87773effe57e6cb21a437383b90837d4ad68873de3cecca3c193f0f ] || exit 1
unzip -q src.zip
cd sqlite-src-3550000
# Generate the parser from source so UPDATE/DELETE LIMIT is actually supported.
flags=(-O2 -fPIC -fcf-protection -fstack-protector-strong -fstack-clash-protection -D_FORTIFY_SOURCE=3
    -DSQLITE_ENABLE_UPDATE_DELETE_LIMIT
    -DSQLITE_ENABLE_COLUMN_METADATA
    -DSQLITE_ENABLE_DBPAGE_VTAB
    -DSQLITE_ENABLE_DBSTAT_VTAB
    -DSQLITE_ENABLE_FTS3
    -DSQLITE_ENABLE_FTS3_PARENTHESIS
    -DSQLITE_ENABLE_FTS3_TOKENIZER
    -DSQLITE_ENABLE_FTS4
    -DSQLITE_ENABLE_FTS5
    -DSQLITE_ENABLE_MATH_FUNCTIONS
    -DSQLITE_ENABLE_PREUPDATE_HOOK
    -DSQLITE_ENABLE_RTREE
    -DSQLITE_ENABLE_SESSION
    -DSQLITE_ENABLE_STMTVTAB
    -DSQLITE_ENABLE_UNLOCK_NOTIFY
    -DSQLITE_LIKE_DOESNT_MATCH_BLOBS
    -DSQLITE_MAX_VARIABLE_NUMBER=250000
    -DSQLITE_MAX_EXPR_DEPTH=1000
    -DSQLITE_SECURE_DELETE
    -DSQLITE_SOUNDEX
    -DSQLITE_USE_URI
    -DSQLITE_ALLOW_ROWID_IN_VIEW
    -DSQLITE_THREADSAFE=1
    -DSQLITE_TEMP_STORE=1
    -DSQLITE_MAX_WORKER_THREADS=8)
CFLAGS="${flags[*]}" ./configure --disable-tcl --disable-static --disable-readline --with-tclsh="$(command -v tclsh8.6)"
make -j4 sqlite3.c sqlite3.h shell.c
pkg=$work/pkg
lib=$pkg/usr/lib/prismos/sqlite
mkdir -p "$lib" "$pkg/usr/bin" "$pkg/DEBIAN"
gcc "${flags[@]}" -DNDEBUG -D_HAVE_SQLITE_CONFIG_H -I. -shared -Wl,-soname,libsqlite3.so.0,-z,relro,-z,now -o "$lib/libsqlite3.so.0" sqlite3.c -lm -ldl -lpthread
gcc "${flags[@]}" -I. -DSQLITE_HAVE_ZLIB -Wl,-z,relro,-z,now,-rpath,/usr/lib/prismos/sqlite \
    shell.c -L"$lib" -l:libsqlite3.so.0 -lz -lm -ldl -lpthread -o "$pkg/usr/bin/prism-sqlite3"
symbols() { nm -D --defined-only "$1" | awk '$3 ~ /^sqlite3_/ {print $3}' | LC_ALL=C sort; }
export LC_ALL=C
missing=$(comm -23 <(symbols /usr/lib/x86_64-linux-gnu/libsqlite3.so.0) <(symbols "$lib/libsqlite3.so.0"))
[ -z "$missing" ] || { echo "$missing" >&2; exit 1; }
result=$(LD_LIBRARY_PATH="$lib" "$pkg/usr/bin/prism-sqlite3" -bail probe.db <<'SQL'
SELECT sqlite_version();
PRAGMA journal_mode=WAL;
PRAGMA synchronous=FULL;
CREATE VIRTUAL TABLE search USING fts5(body);
CREATE VIRTUAL TABLE geo USING rtree(id,lo,hi);
CREATE TABLE test(x);
INSERT INTO test VALUES(1),(2);
DELETE FROM test LIMIT 1;
SELECT count(*) FROM test;
PRAGMA integrity_check;
SQL
)
[ "$result" = $'3.55.0\nwal\n1\nok' ] || exit 1
cat >"$pkg/DEBIAN/control" <<'CONTROL'
Package: prismos-sqlite
Version: 3.55.0-1~beta1
Architecture: amd64
Maintainer: Prism OS Developers <updates@sysvoid.com>
Depends: libc6 (>= 2.41), zlib1g
Description: Private SQLite runtime and command line for Prism OS Beta
CONTROL
dpkg-deb --root-owner-group --build "$pkg" "$dest/prismos-sqlite_3.55.0-1~beta1_amd64.deb"
