#!/usr/bin/env python3
"""Check Mail's actual placement statement against both SQLite runtimes."""
import ast
from pathlib import Path
import sqlite3
import tempfile

source = (Path(__file__).resolve().parents[1] / "src/searchindex.cpp").read_text()
place = source.split("void SearchIndex::place(", 1)[1].split("q.bind", 1)[0]
sql = ast.literal_eval("(" + place.split("Statement q(m_db,", 1)[1].split(");", 1)[0] + ")")
with tempfile.TemporaryDirectory() as folder:
    db = sqlite3.connect(Path(folder) / "mail.db", isolation_level=None)
    db.executescript("""
        PRAGMA journal_mode=WAL;
        CREATE TABLE docs(account TEXT, folder TEXT, uid TEXT, tid INTEGER NOT NULL,
                          PRIMARY KEY(account, folder, uid)) WITHOUT ROWID;
        CREATE INDEX docs_tid ON docs(tid);
    """)
    key = ("account", "Inbox", "42")
    db.execute(sql, (*key, 1))
    db.execute("PRAGMA wal_checkpoint(TRUNCATE)")
    for _ in range(1000):
        db.execute(sql, (*key, 1))
    assert db.total_changes == 1
    assert db.execute("PRAGMA wal_checkpoint(PASSIVE)").fetchone() == (0, 0, 0)
    db.execute(sql, (*key, 2))
    assert db.execute("SELECT tid FROM docs").fetchall() == [(2,)]
    assert db.execute("PRAGMA integrity_check").fetchone() == ("ok",)
    db.close()
print(sqlite3.sqlite_version, "1000 unchanged placements, zero WAL frames, reassignment OK")
