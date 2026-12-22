#!/usr/bin/python3
"""Verify all source files, symlinks, modes and owners before arming a trial."""
from pathlib import Path
import os
import stat
import sys

original, candidate = map(Path, sys.argv[1:])
count = changed = 0
tool = ".local/share/Steam/compatibilitytools.d"
prefixes = {".config",".local/share",".local/state",tool}
def mapped(path):
    parts = list(path.parts)
    for i,name in enumerate(parts):
        parent = "/".join(parts[1:i])
        if ((parent in prefixes and name.startswith(("wildos","org.wildos.")))
                or (parent == "Desktop" and name == "wildos-guide.desktop")
                or (parent == tool+"/prismos-proton" and name=="wildos-run")):
            parts[i] = name.replace("wildos","prismos")
    return Path(*parts)

def verify(path):
    global count,changed
    rel = path.relative_to(original)
    target = candidate/mapped(rel)
    a,b = path.lstat(),target.lstat()
    if (a.st_mode,a.st_uid,a.st_gid) != (b.st_mode,b.st_uid,b.st_gid):
        raise ValueError("mode or ownership")
    if stat.S_ISLNK(a.st_mode) and os.readlink(path) != os.readlink(target):
        raise ValueError("symbolic link")
    if stat.S_ISREG(a.st_mode):
        count += 1
        with path.open("rb") as f, target.open("rb") as g:
            while True:
                left,right = f.read(1048576),g.read(1048576)
                if left != right:
                    break
                if not left:
                    return
        tail = "/".join(rel.parts[1:])
        if tail == tool+"/wildos-proton/wildos-run":
            expect = (candidate.parent/"@.rc521/usr/share/prismos-proton/prismos-run").read_bytes()
        elif tail == ".local/share/Steam/config/config.vdf":
            expect = path.read_bytes().replace(b'"wildos-proton"',b'"prismos-proton"')
        elif tail.startswith((".config/",tool+"/wildos-proton/")) or tail=="Desktop/wildos-guide.desktop":
            expect = path.read_bytes().replace(b"wildos",b"prismos").replace(b"WildOS",b"PrismOS").replace(b"WILDOS",b"PRISMOS")
        else:
            raise ValueError("unexpected edit")
        if target.read_bytes() != expect:
            raise ValueError("incorrect migration")
        changed += 1

def fail(exc):
    raise exc

for base,dirs,files in os.walk(original,onerror=fail):
    for name in dirs+files:
        verify(Path(base)/name)
print(f"Verified {count} files including {changed} expected content migrations")
