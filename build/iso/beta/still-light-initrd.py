#!/usr/bin/env python3
"""Refresh theme assets only, retaining dracut's early archives and metadata."""
from pathlib import Path
import subprocess
import sys

def update(path, root, assets):
    data = path.read_bytes()
    # Dracut may include multiple uncompressed early newc archives.
    offset = 0
    while data[offset:offset+6] == b"070701":
        start = offset
        for name, _, _, end in records(data, start):
            offset = end
        while data[offset] == 0:
            offset += 1
    if not data[offset:].startswith(b"\x28\xb5\x2f\xfd"):
        raise ValueError("Expected a zstd dracut archive")
    body = subprocess.run(["zstd", "-dc"], input=data[offset:], stdout=subprocess.PIPE, check=True).stdout
    result = bytearray()
    pending = set(assets)
    for name, pos, content, end in records(body, 0):
        if name not in pending:
            result.extend(body[pos:end])
            continue
        if int(body[pos+14:pos+22], 16) & 0o170000 != 0o100000:
            raise ValueError(name)
        blob = (root / name).read_bytes()
        result.extend(body[pos:pos+54] + f"{len(blob):08X}".encode() + body[pos+62:content])
        result.extend(blob)
        result.extend(bytes(-len(blob) % 4))
        pending.remove(name)
    if pending or any(body[end:]):
        raise ValueError(f"Unexpected archive layout or missing assets: {pending}")
    result.extend(bytes(-len(result) % 512))
    stream = subprocess.run(["zstd", "-5", "-c"], input=result, stdout=subprocess.PIPE, check=True).stdout
    tmp = path.with_suffix(".still-light.tmp")
    tmp.write_bytes(data[:offset] + stream)
    tmp.chmod(path.stat().st_mode & 0o777)
    tmp.replace(path)

def records(data, pos):
    while True:
        if data[pos:pos+6] != b"070701":
            raise ValueError(f"Expected newc record at {pos}")
        n = int(data[pos+94:pos+102], 16)
        size = int(data[pos+54:pos+62], 16)
        name = data[pos+110:pos+109+n].decode().removeprefix("./")
        content = (pos + 110 + n + 3) & ~3
        end = content + ((size + 3) & ~3)
        yield name, pos, content, end
        if name == "TRAILER!!!":
            break
        pos = end

if __name__ == "__main__":
    update(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:])
