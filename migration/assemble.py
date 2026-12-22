#!/usr/bin/env python3
"""Build the offline RC5.2.1 transaction from the two image roots and local debs."""
from pathlib import Path
import json
import shutil
import subprocess
import sys

old, new, dest, *pools = map(Path, sys.argv[1:])
dest.mkdir(exist_ok=False)
def query(root):
    output = subprocess.check_output(["dpkg-query", "--admindir=" + str(root/"var/lib/dpkg"),
                                      "-W", "-f=${Package} ${Version} ${db:Status-Status}\\n"], text=True)
    return {p:v for p,v,s in map(str.split, output.splitlines()) if s == "installed"}

before, after = query(old), query(new)
names = {p.replace("wildos-", "prismos-"):v for p,v in before.items()}
wanted = {p:v for p,v in after.items() if names.get(p) != v or p.startswith("prismos-")}
# Do not reinstall a browser a user has removed.
wanted.pop("brave-browser", None)
files = {}
for pool in pools:
    for f in pool.glob("*.deb"):
        p = f.name.split("_")[0]
        if p.startswith(("prismos-", "openssh-")) or p in wanted or p == "libwtmpdb0":
            files[p] = f
files["prism-plasma68"] = Path(sys.argv[3]).parent / "prism-plasma68.deb"
for p in names:
    if p.startswith("prismos-") and p not in wanted:
        wanted[p] = names[p]
for p in ("prismos-base","prismos-installer"):
    wanted[p] = wanted[p].replace("+r1681","+r1682")
missing = set(wanted) - files.keys()
if missing:
    sys.exit(f"Missing packages: {sorted(missing)}")
index = {}
for p,f in sorted(files.items()):
    if p.endswith("-dbgsym"):
        continue
    pkg,version,arch = [subprocess.check_output(["dpkg-deb","-f",f,k],text=True).strip()
                        for k in ("Package","Version","Architecture")]
    if p != pkg or arch not in ("amd64","all") or version != wanted.get(p,version):
        sys.exit(f"Wrong binary {p} {pkg} {arch} {version} {wanted.get(p)}")
    shutil.copyfile(f,dest/(p+".deb"))
    index[p] = version
(dest/"versions.json").write_text(json.dumps(index,indent=2,sort_keys=True)+"\n")
with (dest/"SHA256SUMS").open("w") as sums:
    subprocess.run(["sha256sum",*sorted(p+".deb" for p in index),"versions.json"],
                   cwd=dest,stdout=sums,check=True)
print(len(index), "packages")
