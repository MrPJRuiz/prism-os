#!/usr/bin/python3
"""Promote a verified RC5.2.1 trial. Keep the previous bootable until commit."""
from pathlib import Path
import ctypes
import os
import re
import shutil
import subprocess
import sys

def require(condition, message):
    if not condition:
        sys.exit(message)

def run(*args):
    subprocess.run(args, check=True)

def output(*args):
    return subprocess.check_output(args, text=True).strip()

def snapshot(source, dest):
    run("btrfs", "subvolume", "snapshot", source, dest)

def exchange(a,b):
    libc=ctypes.CDLL(None,use_errno=True)
    if libc.renameat2(-100,os.fsencode(a),-100,os.fsencode(b),2):
        raise OSError(ctypes.get_errno(),f"exchange failed at {a}")

def publish(path,data):
    tmp=path.with_name(path.name+".pending")
    with tmp.open("x") as f:
        f.write(data)
        f.flush()
        os.fsync(f.fileno())
    os.replace(tmp,path)
    run("sync","-f",path)

top,boot=map(lambda s:Path(s).resolve(strict=True),sys.argv[1:3])
suffix=sys.argv[3] if len(sys.argv)>3 else ".rc521"
require(suffix in (".rc521",".rc521.first"), "Unexpected trial")
os.chdir(top)
require(output("findmnt","-no","FSROOT","-M",top)=="/","Mount subvolid 5")
uuid=output("findmnt","-no","UUID","-M",top)
bootid=output("findmnt","-no","UUID","-M",boot)
trial=Path("@"+suffix)
require("BUILD_ID=1.0-rc5.2.1\n" in (trial/"usr/lib/prismos/os-release").read_text(),"Wrong trial")
require("BUILD_ID=1.0-rc5.1\n" in Path("@/usr/lib/wildos/os-release").read_text(),"Wrong original")
require((trial/"etc/machine-id").read_bytes()==Path("@/etc/machine-id").read_bytes(),"Different PC")
require(not output("chroot",trial,"dpkg","--audit"),"Package audit failed")
k="7.3.4+deb13-amd64"
kernel="vmlinuz-"+k
initrd="initrd.img-"+k
cfg=boot/"grub/grub.cfg"
custom=boot/"grub/custom.cfg"
old=boot/"prism-rc51"
source=cfg.read_text()
require(not custom.exists() and not old.exists(),"Existing fallback")
require(not re.search(r"^next_entry=.+",output("grub-editenv",boot/"grub/grubenv","list"),re.M),"Pending boot")
require("root=UUID="+uuid in source and bootid in source,"Disk mismatch")
require((boot/kernel).read_bytes()==(trial/"boot"/kernel).read_bytes(),"Different kernel")
run("cmp",boot/"prism-trial/initrd",trial/"boot"/initrd)
require(shutil.disk_usage(boot).free>(boot/initrd).stat().st_size+85000000,"Insufficient boot space")
names=["@home","@log","@tmp","@cache","@libvirt","@winmode","@reset","@snapshots","@"]
for name in names:
    require(Path(name+suffix).is_dir() and not Path(name+".pre1682").exists()
            and not Path(name+".rc51").exists(), "Unexpected layout: "+name)
    if name!="@snapshots":
        require(not output("btrfs","subvolume","list","-o",name+suffix),"Nested trial data")
for name in names:
    snapshot(name+suffix,name+".pre1682")
    snapshot(name,name+".rc51")
for origin,target in [("@snapshots"+suffix,"@snapshots.pre1682"),("@snapshots","@snapshots.rc51")]:
    for line in output("btrfs","subvolume","list","-o",origin).splitlines():
        sub=Path(line.split(" path ",1)[1]).relative_to(origin)
        require(re.fullmatch(r"(\d+/snapshot|rewind/\d+)",str(sub)), "Unexpected restore point")
        (Path(target)/sub).rmdir()
        run("btrfs","subvolume","snapshot","-r",Path(origin)/sub,Path(target)/sub)
dest=Path("@.pre1682")
previous=Path("@.rc51")
fstab=Path("@/etc/fstab").read_text()
require("UUID="+bootid in fstab and "UUID="+uuid in fstab,"Unexpected mounts")
require(set(re.findall(r"subvol=/(@[^, ]*),",fstab))==set(names+["@swap"]),"Unrecognised fstab")
(dest/"etc/fstab").write_text(fstab.replace("/var/lib/wildos/","/var/lib/prismos/"))
rollback="".join(line for line in fstab.splitlines(True) if not re.search(r"\s/boot(/efi)?\s|\s/swap\s|^/swap/",line))
(previous/"etc/fstab").write_text(re.sub(r"subvol=/(@[^, ]*),",r"subvol=/\1.rc51,",rollback))
run("rsync","-a","--exclude=/efi","--exclude=/prism-trial",str(boot)+"/",previous/"boot")
# Bring forward only a newly created shell history. Never replace a trial history.
for user in Path("@home").iterdir():
    history=user/".bash_history"
    destdir=Path("@home.pre1682")/user.name
    if (user.is_dir() and not user.is_symlink() and destdir.is_dir() and not destdir.is_symlink()
        and history.is_file() and not history.is_symlink() and not os.path.lexists(destdir/history.name)):
        run("cp","-a",history,destdir)
for f in ("etc/machine-id","etc/passwd","etc/shadow","var/lib/dpkg/status"):
    run("cmp",trial/f,dest/f)
require(not output("rsync","-anicO","@home"+suffix+"/","@home.pre1682/"),"Home copy differs")
header=source.split("### END /etc/grub.d/00_header ###")[0]
require("save_env next_entry" in header and "function load_video" in header,"Unexpected menu")
def entry(label):
    return re.search("^menuentry '"+re.escape(label)+"' [^\\n]+\\n(.*?)^}",source,re.M|re.S).group(1)
normal=entry("Prism OS RC5.2.1 trial").replace("subvol=@.rc521 ","subvol=@ ").replace("/prism-trial/initrd","/"+initrd)
fallback=entry("Prism OS").replace("subvol=@ ","subvol=@.rc51 ").replace("/"+kernel,"/prism-rc51/"+kernel).replace("/"+initrd,"/prism-rc51/"+initrd)
require("subvol=@.rc51 " in fallback and "/prism-rc51/"+initrd in fallback and "subvol=@ " in normal,"Bad roots")
menu="set timeout_style=menu\nset timeout=5\n"
back="menuentry 'Prism OS RC5.1 (rollback)' --unrestricted --id prism-rc51 {\n"+fallback+"}\n"
main="menuentry 'Prism OS RC5.2.1' --unrestricted --id prism-rc521 {\n"+normal+"}\n"
old.mkdir(mode=0o700)
for name in (kernel,initrd):
    shutil.copy2(boot/name,old/name)
    run("cmp",boot/name,old/name)
shutil.copy2(cfg,old/"before.cfg")
for path,data in [(old/"guard.cfg",header+menu+"set default=0\n"+back),
                  (old/"promoted.cfg",header+menu+main+back),(old/"custom.cfg",'if [ "${recordfail}" != 1 -a -z "${prismos_reason}" ]; then\n    set timeout_style=hidden\n    set timeout=2\nfi\n'+back)]:
    publish(path,data)
    run("grub-script-check",path)
run("cp","-a",dest/"boot/grub/themes/prismos",boot/"grub/themes/")
run("sync","-f",top)
# Once this rescue menu is visible it can start alone, even between exchanges.
publish(cfg,(old/"guard.cfg").read_text())
publish(custom,(old/"custom.cfg").read_text())
os.link(boot/"prism-trial/initrd",boot/(initrd+".candidate"))
os.replace(boot/(initrd+".candidate"),boot/initrd)
run("sync","-f",boot)
for name in names:
    exchange(name,name+".pre1682")
    print("Activated",name,flush=True)
run("sync","-f",top)
run("cmp","@/var/lib/dpkg/status",trial/"var/lib/dpkg/status")
run("cmp",boot/initrd,trial/"boot"/initrd)
publish(cfg,(old/"promoted.cfg").read_text())
run("grub-script-check",cfg)
print("Promotion ready")
