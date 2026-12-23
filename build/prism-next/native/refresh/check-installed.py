"""Compare an offline APT simulation with the complete installed PC inventory."""

from pathlib import Path
import re
import subprocess
import sys


def inventory(lines):
    result = {}
    for line in lines:
        status, package, version, arch = line.split()
        if status == "installed":
            result[package, arch] = version
    return result


def expected(before, plan, native):
    changes = 0
    result = before.copy()
    for line in plan:
        if line.startswith("Remv "):
            name, _, arch = line.split()[1].partition(":")
            key = (name, arch or native)
            if not arch and key not in result:
                key = (name, "all")
            del result[key]
        elif line.startswith("Inst "):
            match = re.match(r"Inst (\S+).*?\((\S+) local-deb \[(\w+)\]\)", line)
            if not match:
                sys.exit("Unexpected install source or format: " + line)
            name, version, arch = match.groups()
            name = name.split(":")[0]
            if arch == native:
                result.pop((name, "all"), None)
            elif arch == "all":
                result.pop((name, native), None)
            result[name, arch] = version
            changes += 1
    if not changes:
        sys.exit("Missing offline install plan")
    return result


if __name__ == "__main__":
    before, plan = map(Path, sys.argv[1:])
    native = subprocess.check_output(["dpkg", "--print-architecture"], text=True).strip()
    wanted = expected(inventory(before.read_text().splitlines()), plan.read_text().splitlines(), native)
    fields = r"${db:Status-Status} ${Package} ${Version} ${Architecture}\n"
    actual = inventory(subprocess.check_output(["dpkg-query", "-W", "-f=" + fields], text=True).splitlines())
    for key in sorted(actual.keys() | wanted.keys()):
        if actual.get(key) != wanted.get(key):
            print(*key, "expected", wanted.get(key), "installed", actual.get(key))
    if actual != wanted:
        sys.exit("Installed packages differ from the offline plan")
    print(f"PASS all {len(actual)} installed packages match the offline plan")
