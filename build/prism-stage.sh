#!/bin/bash
# Run only in a disposable, network-isolated packaging container. /work/root
# is a fresh unsquashfs of the verified upstream image. /work/tree contains
# that same ISO, /work/debs the local packages, /work/p the GRUB package set.
set -euo pipefail
test -e /.dockerenv
cd /work
test -s root/var/lib/dpkg/status
test -e tree/live/vmlinuz
export LANG=C.UTF-8
mkdir -p root/{dev,sys,proc,run/initramfs/live,tmp/prism-debs}
mount -t proc -o ro proc root/proc
trap 'umount root/sys || true; umount root/dev || true; umount root/proc' EXIT
mount --bind /dev root/dev
mount --bind /sys root/sys
mount -o remount,ro,bind root/sys
run_target() {
    chroot root /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin LANG=C.UTF-8 DEBIAN_FRONTEND=noninteractive "$@"
}
bash /src/build/prism-dkms.sh /out /work/debs
for f in debs/*.deb p/libefi*.deb p/grub-common_*.deb p/grub2-common_*.deb; do
    case "$f" in *-dbgsym_*|*winmode-runtime_*) continue;; esac
    cp "$f" root/tmp/prism-debs/
done
run_target bash -ec 'dpkg --force-confnew --unpack /tmp/prism-debs/wildos-speech_*.deb && dpkg --force-confnew --auto-deconfigure --install /tmp/prism-debs/*.deb'
run_target dpkg --configure --pending
run_target dkms --version | grep -Fx dkms-3.5.1
run_target apt-mark manual dkms
if [[ ${PRISM_NEXT:-0} == 1 ]]; then
    # Let APT configure libc6:i386 before unpacking its reverse pre-dependencies.
    (cd /out/vulkan-pool && sha256sum -c /src/build/prism-next/vulkan.sha256)
    mkdir root/tmp/prism-vulkan
    while read -r hash package; do
        cp "/out/vulkan-pool/$package" root/tmp/prism-vulkan/
    done < /src/build/prism-next/vulkan.sha256
    run_target dpkg --add-architecture i386
    run_target bash -ec 'apt-get -y --no-remove --no-install-recommends install /tmp/prism-vulkan/*.deb'
    rm root/tmp/prism-vulkan/*.deb
    rmdir root/tmp/prism-vulkan
fi
run_target apt-get check
# An unpacked copy at the pre-diversion path can create a duplicate Linux menu.
if test -f root/etc/grub.d/10_linux.dpkg-new && test -f root/usr/share/dist-base-files/etc++grub.d++10+-+linux; then
    mv root/etc/grub.d/10_linux.dpkg-new /work/10_linux.pending
fi
run_target update-locale LANG=en_US.UTF-8
echo prism >root/etc/hostname
ln -sfn /usr/share/zoneinfo/America/New_York root/etc/localtime
run_target bash -euo pipefail -s < /src/build/hooks/40-prism-gaming.sh
run_target bash -euo pipefail -s < /src/build/hooks/88-image-manifest.sh
# Do not let the upstream 1001 pin silently undo local branding on reboot.
{
    printf 'Package:'
    for f in root/tmp/prism-debs/*.deb; do
        name=$(dpkg-deb -f "$f" Package)
        case "$name" in wildos-*|calamares) printf ' %s' "$name";; esac
    done
    printf '\nPin: origin deb.wildos.io\nPin-Priority: -1\n'
} > root/etc/apt/preferences.d/00-prism-local.pref
run_target bash -euo pipefail -s < /src/build/hooks/80-live-initrd.sh
test -s root/live-initrd.img
mv root/live-initrd.img tree/live/initrd.img
run_target dpkg --configure --pending
test -z "$(run_target dpkg --audit)"
