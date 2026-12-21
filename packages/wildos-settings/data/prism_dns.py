"""Measure sample DNS lookups inside authenticated DNS-over-TLS sessions."""
from concurrent.futures import ThreadPoolExecutor
import json
import secrets
import socket
import ssl
import statistics
import struct
import sys
import time


def receive(stream, count):
    buf = bytearray()
    while len(buf) < count:
        part = stream.recv(count - len(buf))
        if not part:
            raise EOFError
        buf.extend(part)
    return bytes(buf)


def lookup(stream, name):
    ident = secrets.randbits(16)
    question = b"".join(bytes([len(s)]) + s.encode("ascii") for s in name.split(".")) + b"\0\0\1\0\1"
    packet = struct.pack("!6H", ident, 0x100, 1, 0, 0, 0) + question
    start = time.monotonic()
    stream.sendall(struct.pack("!H", len(packet)) + packet)
    response = receive(stream, int.from_bytes(receive(stream, 2), "big"))
    elapsed = (time.monotonic() - start) * 1000
    seq, flags, questions, answers, _, _ = struct.unpack("!6H", response[:12])
    if (seq != ident or flags & 0xFA0F != 0x8000 or questions != 1 or not answers
            or response[12:12+len(question)].lower() != question or len(response) <= 12+len(question)):
        raise ValueError("Invalid response")
    return elapsed


def probe(endpoint):
    address, host = endpoint.split("#")
    try:
        context = ssl.create_default_context()
        with socket.create_connection((address, 853), timeout=1.8) as conn:
            with context.wrap_socket(conn, server_hostname=host) as stream:
                samples = [lookup(stream, n) for n in ("example.com", "iana.org", "example.org")]
                return {"ms": round(statistics.median(samples), 1),
                        "family": "IPv6" if ":" in address else "IPv4"}
    except (OSError, EOFError, ValueError, struct.error):
        return {}


def measure(args):
    # Compare the primary endpoints on each reachable address family.
    # Never use plaintext DNS to bootstrap a server or retry a failed test.
    with ThreadPoolExecutor(max_workers=8) as workers:
        jobs = {args[i]: [workers.submit(probe, family.split(",")[0])
                          for family in args[i+1:i+3]] for i in range(0, len(args), 3)}
        return {key: min(filter(bool, (job.result() for job in group)),
                         key=lambda result: result["ms"], default={}) for key, group in jobs.items()}


if __name__ == "__main__":
    print(json.dumps(measure(sys.argv[1:])))
