"""Stage only the pinned GPU and Proton inputs. Reject partial or changed downloads."""
import concurrent.futures
import hashlib
import json
from pathlib import Path
import runpy
import shutil
import sys
import urllib.request

packages = Path(__file__).resolve().parents[2] / "packages"
drivers = packages / "prismos-settings/data"
channel = runpy.run_path(str(drivers / "nvidia_channel.py"))
version, base, binary, source = channel["RELEASES"]["latest"]
target = Path(sys.argv[1])
(target / "nvidia").mkdir(parents=True, exist_ok=True)
pin = json.loads((packages / "prismos-proton/data/pinned.json").read_text())
runtime = pin["runtime"]
jobs = [
    (pin["file"], pin["url"], pin["sha512"]),
    (runtime["file"], runtime["url"], runtime["sha256"]),
    ("nvidia/driver.run", f"{base}/NVIDIA-Linux-x86_64-{version}.run", binary),
    ("nvidia/open.tar.gz", f"https://codeload.github.com/NVIDIA/open-gpu-kernel-modules/tar.gz/refs/tags/{version}", source),
]
for line in (drivers / "nvidia-templates.sha256").read_text().splitlines():
    digest, name = line.split()
    if not name.startswith("libxnvctrl0_"):
        jobs.append(("nvidia/" + name, channel["REPO"] + name, digest))


def fetch(job):
    name, url, digest = job
    dest = target / name
    dest.parent.mkdir(parents=True, exist_ok=True)
    algo = "sha512" if len(digest) == 128 else "sha256"
    if dest.is_file() and channel["digest"](dest, algo) == digest:
        return
    temp = dest.with_suffix(dest.suffix + ".part")
    for attempt in range(3):
        try:
            with urllib.request.urlopen(url, timeout=120) as stream, temp.open("wb") as out:
                shutil.copyfileobj(stream, out, 1024 * 1024)
            if channel["digest"](temp, algo) != digest:
                raise ValueError(f"Bad checksum for {name}")
            temp.replace(dest)
            print(name, flush=True)
            return
        except OSError:
            if attempt == 2:
                raise


with concurrent.futures.ThreadPoolExecutor(5) as pool:
    list(pool.map(fetch, jobs))
