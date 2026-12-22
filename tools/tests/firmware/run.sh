#!/bin/bash
# Run in a disposable x86_64 build environment after make bzImage modules.
# Pass a built kernel tree and optional public DER certificates.
set -euo pipefail
kernel=$(realpath "${1:?provide a built Linux source tree}")
shift
here=$(realpath "$(dirname "$0")")
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/root/sys"
n=0
for der in "$@"; do
    cp "$der" "$tmp/root/public$((++n)).der"
done
cd "$tmp"
cp "$here"/{probe.c,init.c,bus.asl} .
echo 'obj-m += probe.o' >Makefile
make -s -C "$kernel" M="$tmp" modules
"$kernel/scripts/sign-file" sha256 "$kernel/certs/signing_key.pem" "$kernel/certs/signing_key.x509" probe.ko
cp probe.ko root/
gcc -Wall -static -o root/init init.c
(cd root && find . | cpio --quiet -o -H newc) >probe.img
# An unrelated invalid resource should still be diagnosed.
sed '0,/MSFT8000/s/MSFT8000/PRSM0003/' bus.asl >other.asl
for table in bus other; do
    iasl "$table.asl"
    for machine in q35 pc; do
        log=$machine-$table.log
        timeout 60 qemu-system-x86_64 -machine "$machine,accel=kvm:tcg" -cpu max \
            -m 1024 -nodefaults -display none -nic none -serial stdio -no-reboot \
            -kernel "$kernel/arch/x86/boot/bzImage" -initrd probe.img \
            -acpitable file="$table.aml" -append 'console=ttyS0 panic=1' >"$log" 2>&1 ||
            { tail -40 "$log"; exit 1; }
        grep -q 'PRISM TEST failures=0' "$log" || { tail -40 "$log"; exit 1; }
        count=$(grep -c 'Invalid 7-bit I2C address 0xffff' "$log" || :)
        expected=0
        if [[ $table == other ]]; then expected=1; fi
        [[ $count == "$expected" ]] || { tail -40 "$log"; exit 1; }
        echo "PASS $machine $table ($n certificate samples)"
    done
done
