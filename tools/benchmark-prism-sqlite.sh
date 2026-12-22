#!/bin/bash
# Run on a scratch directory on the filesystem under test. The first argument
# is the matching SQLite source tree, unpacked and built with sqlite3.h.
set -euo pipefail
src=$(realpath "${1:?Provide the SQLite 3.55.0 source directory}")
work=$(mktemp -d "$PWD/prism-sqlite.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cd "$work"
unset LD_LIBRARY_PATH
gcc -O2 -I"$src" -DSQLITE_THREADSAFE=1 "$src/test/speedtest1.c" -o bench -l:libsqlite3.so.0 -lm -ldl -lpthread
for round in 1 2 3; do
    case $round in
        1) order="system prism wal" ;;
        2) order="prism wal system" ;;
        3) order="wal system prism" ;;
    esac
    for mode in $order; do
        unset LD_LIBRARY_PATH
        args=()
        if [ "$mode" != system ]; then
            export LD_LIBRARY_PATH=/usr/lib/prismos/sqlite
            python3 -c 'import sqlite3; assert sqlite3.sqlite_version == "3.55.0"'
        fi
        if [ "$mode" = wal ]; then args=(--journal wal --checkpoint); fi
        echo "Round $round $mode"
        db="$work/$round-$mode.db"
        ./bench --size 1000 "${args[@]}" "$db"
        python3 -c 'import sqlite3,sys; db=sqlite3.connect(sys.argv[1]); assert db.execute("PRAGMA quick_check").fetchone()==("ok",); db.close()' "$db"
        unlink "$db"
    done
done
