"""Check the unpacked Beta root for Qt 5 libraries and binary dependencies."""

import mmap
import os
from pathlib import Path
import sys


def check(root):
    count = 0
    problems = []
    for directory in ("usr", "opt"):
        base = root / directory
        if not base.is_dir():
            raise SystemExit(f"Missing image directory {base}")
        for parent, _, files in os.walk(base, onerror=fail):
            for name in files:
                path = Path(parent, name)
                if path.match("libQt5*.so*"):
                    problems.append(path)
                    continue
                if path.is_symlink() or not path.is_file():
                    continue
                with path.open("rb") as stream:
                    if stream.read(4) != b"\x7fELF":
                        continue
                    count += 1
                    with mmap.mmap(stream.fileno(), 0, access=mmap.ACCESS_READ) as data:
                        if data.find(b"libQt5") >= 0:
                            problems.append(path)
    if problems:
        raise SystemExit("Review Qt 5 references in\n" + "\n".join(map(str, problems)))
    if not count:
        raise SystemExit("No ELF files found")
    print(f"Checked {count} ELF files for Qt 5 references")


def fail(error):
    raise error


if __name__ == "__main__":
    check(Path(sys.argv[1]))
