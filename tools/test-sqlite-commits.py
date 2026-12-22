#!/usr/bin/env python3
"""Measure commits on the target filesystem, then check process-crash recovery."""
import os
import sqlite3
import statistics
import tempfile
import time
from pathlib import Path

def trial(path, mode, batch):
    db = sqlite3.connect(path, isolation_level=None)
    assert db.execute("PRAGMA journal_mode=" + mode).fetchone()[0] == mode
    db.execute("PRAGMA synchronous=FULL")
    assert db.execute("PRAGMA synchronous").fetchone() == (2,)
    db.execute("CREATE TABLE items (id INTEGER PRIMARY KEY, payload BLOB)")
    start = time.perf_counter()
    for i in range(0, 1000, batch):
        db.execute("BEGIN")
        db.executemany("INSERT INTO items VALUES (?, zeroblob(512))", [(j,) for j in range(i, i + batch)])
        db.execute("COMMIT")
    if mode == "wal":
        assert db.execute("PRAGMA wal_checkpoint(TRUNCATE)").fetchone()[0] == 0
    db.close()
    elapsed = time.perf_counter() - start
    pid = os.fork()
    if not pid:
        writer = sqlite3.connect(path, isolation_level=None)
        writer.execute("PRAGMA synchronous=FULL")
        writer.execute("INSERT INTO items VALUES (1000, zeroblob(512))")
        writer.execute("BEGIN")
        writer.execute("DELETE FROM items")
        os._exit(0)
    assert os.waitpid(pid, 0)[1] == 0
    check = sqlite3.connect(path)
    assert check.execute("PRAGMA integrity_check").fetchone() == ("ok",)
    assert check.execute("SELECT count(*),max(id) FROM items").fetchone() == (1001, 1000)
    check.close()
    return elapsed

if __name__ == "__main__":
    print(sqlite3.sqlite_version)
    with tempfile.TemporaryDirectory(dir=".") as folder:
        for mode in ("delete", "wal"):
            for batch in (1, 50):
                times = [trial(Path(folder) / f"{mode}-{batch}-{i}.db", mode, batch) for i in range(3)]
                print(mode, batch, round(statistics.median(times) * 1000, 2), "ms")
