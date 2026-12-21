#!/usr/bin/env python3
"""Check a source snapshot, extracted package or mounted image without executing it."""
import argparse
import os
from pathlib import Path
import re
import stat
import sys


LEGACY = re.compile(rb"wild[ _-]?os", re.I)
CHAR_ARRAY = re.compile(rb"'w'\s*,\s*'i'\s*,\s*'l'\s*,\s*'d'\s*,\s*'o'\s*,\s*'s'", re.I)
NOTICE = re.compile(rb"copyright|^Bug: https://github\.com/wildorigins/[^ /]+/issues/\d+$", re.I)
VIRTUAL = {"dev", "proc", "sys", "run", "tmp"}


def stale(data):
    # Qt and Windows also store UTF-16 literals. Check both byte orders.
    lower = data.lower()
    if b"'w'" in lower and CHAR_ARRAY.search(data):
        return True
    if b"wild" not in lower and b"w\0i\0l\0d" not in lower:
        return False
    if b"\0" in data:
        if b"w\0i\0l\0d" in lower:
            if LEGACY.search(data.replace(b"\0", b"")):
                return True
        return bool(LEGACY.search(data))
    if not LEGACY.search(data):
        return False
    return any(LEGACY.search(line) and not NOTICE.search(line) for line in data.splitlines())


def contents(path):
    with path.open("rb") as stream:
        tail = b""
        while chunk := stream.read(1024 * 1024):
            block = tail + chunk
            if stale(block):
                return True
            tail = block[-64:]
    return False


def check(root, image):
    errors = 0
    count = 0

    def fail(exc):
        raise exc

    for base, dirs, files in os.walk(root, onerror=fail):
        if image and Path(base) == root:
            dirs[:] = [d for d in dirs if d not in VIRTUAL]
        for name in dirs + files:
            path = Path(base) / name
            mode = path.lstat().st_mode
            count += 1
            if LEGACY.search(os.fsencode(name)):
                reason = "path"
            elif stat.S_ISLNK(mode) and LEGACY.search(os.fsencode(os.readlink(path))):
                reason = "link"
            elif stat.S_ISREG(mode) and contents(path):
                reason = "content"
            else:
                continue
            print(f"{reason}: {path}", file=sys.stderr)
            errors += 1
    print(f"Checked {count} entries in {root}, {errors} legacy references")
    return errors


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--image", action="store_true", help="skip virtual and temporary filesystems")
    parser.add_argument("paths", type=Path, nargs="+")
    args = parser.parse_args()
    sys.exit(bool(sum(check(path, args.image) for path in args.paths)))
