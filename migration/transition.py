#!/usr/bin/python3
"""Run only in an isolated, disposable snapshot of a stopped RC5.1 installation."""
from pathlib import Path
import json
import os
import subprocess
import sys

old, new = "wildos", "prismos"
payload = Path("/run/upgrade")
def check(ok, why):
    if not ok:
        sys.exit(why)

def read(*cmd):
    return subprocess.check_output(cmd, text=True).strip()

def packages():
    rows = read("dpkg-query", "-W", "-f=${Package} ${Architecture} ${Version} ${db:Status-Status}\\n")
    return {(p,a):v for p,a,v,s in map(str.split, rows.splitlines()) if s == "installed"}

def translate(s):
    return s.replace(old,new).replace("WildOS","PrismOS").replace("WILDOS","PRISMOS")

def move(p):
    q = p.with_name(translate(p.name))
    if p != q:
        check(not os.path.lexists(q), f"Name conflict: {q}")
        p.rename(q)
    if q.is_symlink():
        link = os.readlink(q)
        if translate(link) != link:
            st = q.lstat()
            q.unlink()
            q.symlink_to(translate(link))
            os.lchown(q, st.st_uid, st.st_gid)
    return q

def rewrite(p, account=False):
    if p.is_symlink() or not p.is_file():
        return
    data = p.read_bytes()
    if b"\x00" in data:
        return
    s = data.decode("utf8","surrogateescape")
    t = s.replace("wildos-setup","prismos-setup") if account else translate(s)
    if p.name == "prismos.sources":
        t = t.replace("URIs: https://updates.sysvoid.com/prism\n",
                      "URIs: https://updates.sysvoid.com/prism/prismos\n")
    if s != t:
        check(p.stat().st_nlink == 1, f"Hard-linked setting: {p}")
        p.write_bytes(t.encode("utf8","surrogateescape"))

def settings(home):
    # Only migrate desktop integration. Documents, saves and browser profiles are opaque.
    for rel in (".config", ".local", ".local/share", ".local/state", "Desktop",
                ".local/share/Steam", ".local/share/Steam/config",
                ".local/share/Steam/compatibilitytools.d", ".config/kdedefaults",
                ".config/gtk-3.0", ".config/gtk-4.0"):
        check(not (home/rel).is_symlink(), "Review redirected profile directory: "+rel)
    for rel in (".config",".local/share",".local/state","Desktop",
                ".local/share/Steam/compatibilitytools.d"):
        d = home/rel
        if not d.is_dir() or d.is_symlink():
            continue
        for f in d.iterdir():
            if f.name.startswith(("wildos","org.wildos.")) and (rel != "Desktop" or f.name == "wildos-guide.desktop"):
                q = move(f)
                if q.suffix == ".desktop":
                    rewrite(q)
    for name in ("kglobalshortcutsrc","kwinrc","kwinrulesrc","plasmashellrc",
                 "kactivitymanagerd-statsrc","plasma-org.kde.plasma.desktop-appletsrc",
                 "gtk-3.0/settings.ini","gtk-4.0/settings.ini","kdeglobals","mimeapps.list",
                 "kdedefaults/package","kdedefaults/kwinrc","kdedefaults/kdeglobals",
                 "kdedefaults/plasmarc","kdedefaults/ksplashrc"):
        rewrite(home/".config"/name)
    steam = home/".local/share/Steam"
    tool = steam/"compatibilitytools.d/prismos-proton"
    if tool.is_dir() and not tool.is_symlink():
        for name in ("compatibilitytool.vdf", "toolmanifest.vdf"):
            rewrite(tool/name)
        runner = tool/"wildos-run"
        if runner.is_file() and not runner.is_symlink():
            runner = move(runner)
            check(runner.stat().st_nlink == 1, "Shared Steam runner")
            runner.write_bytes(Path("/usr/share/prismos-proton/prismos-run").read_bytes())
        config = steam/"config/config.vdf"
        if config.is_file() and not config.is_symlink():
            check(config.stat().st_nlink == 1, "Shared Steam configuration")
            data = config.read_bytes()
            config.write_bytes(data.replace(b'"wildos-proton"', b'"prismos-proton"'))

check(Path("/run/isolated-rc521").is_file() and not Path("/run/systemd/system").exists(),
      "Offline snapshot required")
check("BUILD_ID=1.0-rc5.1\n" in Path("/etc/os-release").read_text(), "Unexpected release")
check(not read("dpkg","--audit"),"Repair package state first")
before = packages()
versions = json.loads((payload/"versions.json").read_text())
check(("wildos-base","all") in before and before["wildos-base","all"].endswith("+r1680"),
      "Expected build 1680")
check(not any(p.startswith("prismos-") for p,a in before),"Mixed package namespaces")
check(not Path("/etc/wildos/security-keys/u2f_keys").exists(), "Hardware key needs separate enrollment plan")
targets = set()
for (p,a),v in before.items():
    name = translate(p)
    if p.startswith("wildos-") or "+wildos" in v:
        check(name in versions, "Missing replacement: "+name)
    if name in versions and (v != versions[name] or name != p):
        check(a in ("amd64","all"),"Unsupported architecture: "+p)
        if not (p.startswith("wildos-") or "+wildos" in v):
            check(subprocess.call(["dpkg","--compare-versions",v,"lt",versions[name]]) == 0,
                  "Would downgrade "+p)
        targets.add(name)
if "openssh-client" in targets:
    targets.add("openssh-common")
check(not set(read("apt-mark","showhold").split()).intersection(
    p for p,a in before if translate(p) in targets), "Held package in transaction")

# Move the installed package identities, their file lists and diversion owners
# together. dpkg still gets the ORIGINAL versions and conffile checksums.
for base in ("/usr", "/opt/prism68", "/etc", "/var/lib/dpkg/info",
             "/var/lib/systemd","/var/lib/dpkg/alternatives","/var/lib/pam"):
    for root,dirs,files in os.walk(base,topdown=False):
        for name in files+dirs:
            p = Path(root)/name
            if translate(name) != name or p.is_symlink():
                move(p)
move(Path("/var/lib/wildos"))
for name in ("passwd","group","gshadow","shadow"):
    rewrite(Path("/etc")/name,account=True)
for name in ("diversions","statoverride","triggers/File"):
    rewrite(Path("/var/lib/dpkg")/name)
for name in ("apt/extended_states","prismos/package-sources"):
    rewrite(Path("/var/lib")/name)
for directory in ("/var/lib/pam", "/var/lib/dpkg/alternatives"):
    for p in Path(directory).glob("*"):
        rewrite(p)
db = Path("/var/lib/dpkg/status")
db.write_text("".join(line if line.startswith("Version: ") else translate(line)
                      for line in db.read_text().splitlines(True)))
for p in Path("/var/lib/dpkg/info").iterdir():
    if p.name.startswith("prismos-") or p.suffix in (".list",".conffiles",".triggers"):
        rewrite(p)
for p in Path("/etc").rglob("*"):
    if p.is_file() and not p.is_symlink() and (p.parts[2] in (
        "pam.d","apt","xdg","skel","plymouth","gtk-3.0","gtk-4.0","sddm.conf.d",
        "chromium.d","systemd","default","dracut.conf.d","libvirt","grub.d") or p.name=="fstab"):
        rewrite(p)

subprocess.run(["dpkg","--force-confold","--install",*[str(payload/(p+".deb")) for p in sorted(targets)]],
               check=True)
for home in Path("/home").iterdir():
    if home.is_dir() and not home.is_symlink():
        # Drop privileges before touching any user-controlled paths.
        uid = home.stat().st_uid
        if uid < 1000:
            continue
        pid = os.fork()
        if pid == 0:
            os.setgroups([])
            os.setgid(home.stat().st_gid)
            os.setuid(uid)
            settings(home)
            os._exit(0)
        check(os.waitpid(pid, 0)[1] == 0, "Profile migration failed")
after = packages()
for (p,a),v in before.items():
    q = translate(p)
    check(after.get((q,a)) == (versions[q] if q in targets else v),"Lost or changed package: "+p)
check(not read("dpkg","--audit"),"Unconfigured packages")
subprocess.run(["apt-get","check"],check=True)
check(read("dpkg-divert","--listpackage","/etc/grub.d/30_uefi-firmware")=="prismos-base","GRUB owner")
check("BUILD_ID=1.0-rc5.2.1\n" in Path("/etc/os-release").read_text(),"Wrong build")
check("https://updates.sysvoid.com/prism/prismos\n" in Path("/etc/apt/sources.list.d/prismos.sources").read_text(),"Source mismatch")
print("Verified",len(before),"installed packages,",len(targets),"transaction packages",flush=True)
