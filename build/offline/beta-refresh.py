"""Apply reviewed upgrades in the staged Beta chroot or check its offline pool."""
import argparse
import hashlib
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def read_lock(path):
    contents = sys.stdin.read() if str(path) == "-" else path.read_text()
    rows = [line.split() for line in contents.splitlines()]
    result = {name: (version, sha) for name, version, sha in rows}
    if not result or len(rows) != len(result):
        raise SystemExit(f"Invalid package list {path}")
    return result


def verify(pool, lock):
    found = {}
    names = {key.partition(":")[0] for key in lock}
    for path in pool.glob("*.deb"):
        if path.name.partition("_")[0] not in names:
            continue
        fields = subprocess.check_output(["dpkg-deb", "-f", path, "Package", "Architecture", "Version"], text=True)
        data = dict(line.split(": ", 1) for line in fields.splitlines())
        key = data["Package"]
        if data["Architecture"] != "all":
            key += ":" + data["Architecture"]
        if key not in lock:
            continue
        with path.open("rb") as stream:
            sha = hashlib.file_digest(stream, "sha256").hexdigest()
        if key in found or (data["Version"], sha) != lock[key]:
            raise SystemExit(f"Unexpected package {path}")
        found[key] = path
    if found.keys() != lock.keys():
        raise SystemExit(f"Missing packages {sorted(lock.keys() - found.keys())}")
    return found.values()


def check_installed(lock):
    for name, (version, _) in lock.items():
        value = subprocess.check_output(["dpkg-query", "-W", "-f=${db:Status-Status} ${Version}", name], text=True)
        if value != "installed " + version:
            raise SystemExit(f"{name} expected {version}, found {value}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["install", "check", "pool"])
    parser.add_argument("manifest", type=Path)
    parser.add_argument("--pool", type=Path)
    args = parser.parse_args()
    lock = read_lock(args.manifest)
    if args.action == "pool":
        if not args.pool:
            parser.error("--pool is required")
        verify(args.pool, lock)
        return
    suites = [s for s in Path("/etc/apt/sources.list.d/prismos.sources").read_text().splitlines()
              if s.startswith("Suites:")]
    # Both release images share the lock. Only Beta may be modified here.
    if suites != ["Suites: beta"] and not (args.action == "check" and suites == ["Suites: stable"]):
        raise SystemExit("Requires a staged Beta root (Stable is check-only)")
    if args.action == "install":
        with tempfile.TemporaryDirectory() as tmp:
            specs = [name + "=" + version for name, (version, _) in lock.items()]
            if args.pool:
                for package in verify(args.pool, lock):
                    shutil.copyfile(package, Path(tmp) / package.name)
            else:
                subprocess.run(["apt-get", "--error-on=any", "update"], check=True)
                subprocess.run(["apt-get", "download", *specs], cwd=tmp, check=True)
            verify(Path(tmp), lock)
            # Keep installed packages marked automatic if they were automatic before.
            manual = set(subprocess.check_output(["apt-mark", "showmanual"], text=True).split())
            subprocess.run(["apt-get", "-y", "--no-remove", "--no-install-recommends",
                            "-o", "Dir::Etc::sourcelist=/dev/null", "-o", "Dir::Etc::sourceparts=-",
                            "install", *map(str, Path(tmp).glob("*.deb"))], check=True)
            added = set(subprocess.check_output(["apt-mark", "showmanual"], text=True).split()) - manual
            if added:
                subprocess.run(["apt-mark", "auto", *sorted(added)], check=True)
            subprocess.run(["apt-get", "check"], check=True)
    check_installed(lock)


if __name__ == "__main__":
    main()
