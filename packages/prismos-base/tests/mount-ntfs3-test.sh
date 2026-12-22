#!/bin/sh
# Runs mount.ntfs3 against stand-ins for mount, modprobe, ntfs-3g and
# ntfs-3g.probe that log how they were called, so no drive is touched.
set -u
here=$(cd "$(dirname "$0")" && pwd)
helper=$here/../files/ntfs/mount.ntfs3
work=$(mktemp -d)
bin=$work/bin
mkdir -p "$bin"
log=$work/log

stub() {
    printf '#!/bin/sh\necho "%s $*" >> "%s"\nexit ${%s:-0}\n' "$1" "$log" "$2" > "$bin/$1"
    chmod +x "$bin/$1"
}
stub mount MOUNT_RC
stub modprobe MODPROBE_RC
stub ntfs-3g FUSE_RC
stub ntfs-3g.probe PROBE_RC

failures=0
check() {
    name=$1; want=$2; rc=$3; want_rc=$4
    if [ "$(cat "$log")" != "$want" ] || [ "$rc" != "$want_rc" ]; then
        echo "FAIL $name"
        echo "  want ($want_rc): $want"
        echo "  got  ($rc): $(cat "$log")"
        failures=$((failures + 1))
    else
        echo "ok   $name"
    fi
}

run() {
    : > "$log"
    PATH=$bin:/usr/bin:/bin "$@" sh "$helper" /dev/nvme0n1p3 /mnt/shared -o "$opts"
}

# What udisks hands over when Files opens a drive.
opts=rw,nodev,nosuid,uhelper=udisks2,uid=1000,gid=1000
MODPROBE_RC=1 run env; rc=$?
check "clean drive, kernel ntfs" "ntfs-3g.probe --readwrite /dev/nvme0n1p3
modprobe -q ntfs3
mount -i -n -t ntfs -o rw,nodev,nosuid,uid=1000,gid=1000,windows_names /dev/nvme0n1p3 /mnt/shared" $rc 0

MODPROBE_RC=1 PROBE_RC=14 run env; rc=$?
check "hibernated goes to ntfs-3g" "ntfs-3g.probe --readwrite /dev/nvme0n1p3
ntfs-3g /dev/nvme0n1p3 /mnt/shared -o rw,nodev,nosuid,uid=1000,gid=1000,windows_names" $rc 0

MODPROBE_RC=1 PROBE_RC=15 FUSE_RC=21 run env; rc=$?
check "unclean goes to ntfs-3g, its failure kept" "ntfs-3g.probe --readwrite /dev/nvme0n1p3
ntfs-3g /dev/nvme0n1p3 /mnt/shared -o rw,nodev,nosuid,uid=1000,gid=1000,windows_names" $rc 21

MODPROBE_RC=1 MOUNT_RC=32 run env; rc=$?
check "kernel refuses, ntfs-3g tries" "ntfs-3g.probe --readwrite /dev/nvme0n1p3
modprobe -q ntfs3
mount -i -n -t ntfs -o rw,nodev,nosuid,uid=1000,gid=1000,windows_names /dev/nvme0n1p3 /mnt/shared
ntfs-3g /dev/nvme0n1p3 /mnt/shared -o rw,nodev,nosuid,uid=1000,gid=1000,windows_names" $rc 0

run env; rc=$?
check "a kernel with ntfs3 uses it" "ntfs-3g.probe --readwrite /dev/nvme0n1p3
modprobe -q ntfs3
mount -i -n -t ntfs3 -o rw,nodev,nosuid,uid=1000,gid=1000,windows_names /dev/nvme0n1p3 /mnt/shared" $rc 0

# The reporter's kind of fstab line, written for ntfs3 on another system.
opts=rw,uid=1000,gid=1000,umask=022,nofail,x-systemd.device-timeout=10s,windows_names,prealloc,nohidden,iocharset=utf8
MODPROBE_RC=1 run env; rc=$?
check "ntfs3 options sorted for ntfs" "ntfs-3g.probe --readwrite /dev/nvme0n1p3
modprobe -q ntfs3
mount -i -n -t ntfs -o rw,uid=1000,gid=1000,umask=022,windows_names,nohidden,iocharset=utf8 /dev/nvme0n1p3 /mnt/shared" $rc 0

MODPROBE_RC=1 PROBE_RC=14 run env; rc=$?
check "ntfs3 options sorted for ntfs-3g" "ntfs-3g.probe --readwrite /dev/nvme0n1p3
ntfs-3g /dev/nvme0n1p3 /mnt/shared -o rw,uid=1000,gid=1000,umask=022,windows_names" $rc 0

# Read-only writes nothing, so a hibernated drive needs no probe.
opts=ro,uid=1000
MODPROBE_RC=1 PROBE_RC=14 run env; rc=$?
check "read-only skips the probe" "modprobe -q ntfs3
mount -i -n -t ntfs -o ro,uid=1000,windows_names /dev/nvme0n1p3 /mnt/shared" $rc 0

opts=rw
: > "$log"
PATH=$bin:/usr/bin:/bin sh "$helper" /dev/nvme0n1p3 /mnt/shared -f -o rw; rc=$?
check "fake mount does nothing" "" $rc 0

exit $failures
