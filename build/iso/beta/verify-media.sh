#!/bin/bash
# Inspect the finished ISO, independently of the staging tree. Use the
# trusted Prism signing key from the builder, never one extracted from media.
set -euo pipefail
drivers=$(realpath "$(dirname "$0")/../../../packages/prismos-settings/data")
boot_lock=$(realpath "$(dirname "$0")/boot-stack.sha256")
iso=$(realpath "${1:?ISO path}")
key=$(realpath "${2:?trusted Prism archive key}")
suite=${3:-beta}
case "$suite" in stable|beta) ;; *) exit 2 ;; esac
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
checkisomd5 "$iso" </dev/null
cd "$scratch"
xorriso -indev "$iso" -pvd_info -report_system_area plain >layout.log 2>&1
grep -Eq '^Volume Id +: PRISMOS$' layout.log
grep -Eq '^System area summary: .*grub2-mbr .*GPT' layout.log
grep -Eq '^GPT type GUID +: +2 +28732ac11ff8d211ba4b00a0c93ec93b$' layout.log
xorriso -osirrox on -indev "$iso" -extract / . >extract.log 2>&1 || { tail extract.log; exit 1; }
test -f .miso
sqv --keyring "$key" LiveOS/reset.sha256.sig LiveOS/reset.sha256
sha256sum --check LiveOS/reset.sha256
grub-script-check boot/grub/grub.cfg
sbverify --list live/vmlinuz | grep 'Debian Secure Boot Signer'
test -s EFI/boot/bootx64.efi
test -s EFI/boot/grubx64.efi
test -s EFI/boot/mmx64.efi
if [[ $suite == beta ]]; then
    grep '  pool/grub-efi-amd64-signed_' "$boot_lock" |
        sed 's@  pool/@  pool/efi/@' | sha256sum -c -
    dpkg-deb --fsys-tarfile pool/efi/grub-efi-amd64-signed_*.deb |
        tar -xOf - ./usr/lib/grub/x86_64-efi-signed/gcdx64.efi.signed | cmp - EFI/boot/grubx64.efi
fi
fs=LiveOS/squashfs.img
test "$(stat -c %s "$fs")" -lt 4294967296
unsquashfs -l "$fs" >paths
for helper in prismos-settings/data/graphics-driver-trial prismos-setup/data/prismos-setup-session prismos-setup/data/prismos-wallet-login prismos-settings/data/settings-wifi-driver prismos-proton/data/prism-after-desktop; do
    unsquashfs -cat "$fs" "usr/libexec/prismos/${helper##*/}" | cmp "$drivers/../../$helper" -
done
unsquashfs -cat "$fs" usr/libexec/prismos-installer/graphics | cmp "$drivers/../../prismos-installer/files/libexec/graphics" -
for unit in system/prism-first-{eac,steam} user/{prism-first-proton,prism-gaming-progress}; do
    unsquashfs -cat "$fs" "usr/lib/systemd/$unit.service" | grep -F 'prism-after-desktop'
done
for p in usr/bin/{prismos-welcome,calamares} usr/lib/prismos/startup-manager \
    usr/libexec/prismos-installer/target-boot usr/libexec/prismos-live/install-session \
    usr/lib/systemd/system/prism-install.service usr/share/wallpapers/PrismIdle/day-4K.png \
    etc/dracut.conf.d/91-prism-target.conf; do
    grep -Fxq "squashfs-root/$p" paths || { echo "Missing $p" >&2; exit 1; }
done
if grep -E '(620\.70\.10.*\.deb|/var/lib/dkms/mok.key|/var/lib/prismos/driver-signing/key.priv|/NVIDIA-Linux-.*\.run)$' paths; then
    exit 1
fi
unsquashfs -cat "$fs" etc/apt/sources.list.d/prismos.sources | grep -Fx "Suites: $suite"
unsquashfs -cat "$fs" usr/share/prism-offline/driver-version | grep -Fx 620.85.02
unsquashfs -cat "$fs" usr/sbin/prism-enroll | cmp "$drivers/../../prismos-base/files/libexec/prism-enroll" -
for helper in prism-mok-retire prism-mok-review; do
    unsquashfs -cat "$fs" "usr/libexec/prismos/$helper" | cmp "$drivers/../../prismos-base/files/libexec/$helper" -
done
for page in welcomeq calamares-navigation; do
    unsquashfs -cat "$fs" "etc/calamares/branding/prismos/$page.qml" | cmp "$drivers/../../prismos-installer/files/calamares/branding/prismos/$page.qml" -
done
# Both channels use the same signed live kernel and offline installer.
(
    mkdir -p db
    unsquashfs -cat "$fs" var/lib/dpkg/status >db/status
    for pkg in prismos-base prismos-settings prismos-branding prismos-shell prismos-startup prismos-installs prismos-proton; do
        revision=1701
        if [[ $pkg != prismos-installs && $pkg != prismos-proton && $suite == beta ]]; then revision=1703; fi
        dpkg-query --admindir="$PWD/db" -W -f='${Status} ${Version}\n' "$pkg" | grep -E "^install ok installed .+\+r${revision}$"
    done
    if [[ $suite == beta ]]; then
        unsquashfs -cat "$fs" usr/share/prismos/notes.json | python3 -c 'import json,sys; sys.exit(json.load(sys.stdin)["builds"][0]["build"] != 1703)'
        unsquashfs -cat "$fs" usr/libexec/prismos/flow3-review | grep -Fq '+flow3+r1703'
        unsquashfs -cat "$fs" usr/libexec/prismos/prism-efi | cmp "$drivers/../../prismos-base/files/libexec/prism-efi" -
        unsquashfs -cat "$fs" usr/libexec/prismos-installer/check-computer | cmp "$drivers/../../prismos-installer/files/libexec/check-computer" -
        for page in graphics calamares-navigation; do
            unsquashfs -cat "$fs" "etc/calamares/branding/prismos/$page.qml" |
                cmp "$drivers/../../prismos-installer/files/calamares/branding/prismos/$page.qml" -
        done
    fi
    k=$(unsquashfs -cat "$fs" usr/share/prism-offline/kernel)
    test "$k" = 7.4-amd64
    # Source linux-signed-amd64 7.4+1~exp1. Check the exact signed kernel,
    # independent of the local signing step for the installed OS payload.
    echo 'bf26df1e83d422e248d80aec70478358226562f8404caceb6cbbf89291881b4f  live/vmlinuz' | sha256sum -c -
    if [[ $suite == beta ]]; then
        grep -Fxq squashfs-root/etc/prismos/single-boot paths
        # A stale executable hook requests an external GRUB module on EFI.
        unsquashfs -ll "$fs" etc/grub.d/25_bli | grep -E '^-rw-r--r-- .*etc/grub.d/25_bli$'
        grep -Fxq squashfs-root/usr/share/icons/hicolor/48x48/apps/steam.png paths
        grep -Fxq squashfs-root/usr/share/prismos/lock-ui/LightGlass.qml paths
        unsquashfs -cat "$fs" "usr/lib/modules/$k/vmlinuz" | cmp live/vmlinuz -
        unsquashfs -cat "$fs" usr/lib/prismos/grub.d/single-boot | cmp "$drivers/../../prismos-base/files/grub/single-boot" -
        unsquashfs -cat "$fs" usr/share/prism-beta-graphics/debian-kernel | grep -Fx "$k $(sha256sum live/vmlinuz | cut -d' ' -f1)"
        if grep -Fxq squashfs-root/usr/share/prism-beta-graphics/linux.deb paths; then exit 1; fi
        test "$(grep -c '^squashfs-root/boot/vmlinuz-' paths)" = 1
        unsquashfs -cat "$fs" "boot/config-$k" >primary.config
        grep -Fx 'CONFIG_MODULE_SIG=y' primary.config
    else
        unsquashfs -cat "$fs" usr/share/prism-beta-graphics/linux.deb >primary.deb
        test "$(dpkg-deb -f primary.deb Package)" = prismos-linux74
        test "$(dpkg-deb -f primary.deb Version)" = 7.4.0-4
        dpkg-deb --fsys-tarfile primary.deb | tar -xOf - ./boot/config-7.4.0-prism-beta4 >primary.config
        grep -Fx 'CONFIG_MODULE_SIG_ALL=y' primary.config
    fi
    grep -Fx 'CONFIG_GCC_VERSION=160200' primary.config
    grep -Fx 'CONFIG_LOCK_DOWN_IN_EFI_SECURE_BOOT=y' primary.config
    grep -Fxq squashfs-root/usr/bin/x86_64-linux-gnu-gcc-16 paths
    unsquashfs -cat "$fs" "boot/vmlinuz-$k" | cmp live/vmlinuz -
    grep -Fxq "squashfs-root/boot/initrd.img-$k" paths
    grep -Fxq squashfs-root/usr/bin/unshare paths
    grep -Fxq squashfs-root/usr/libexec/prismos-installer/stage-proton paths
    unsquashfs -cat "$fs" usr/share/prismos-proton/pinned.json >pinned.json
    cmp pinned.json "$drivers/../../prismos-proton/data/pinned.json"
    python3 -I "$drivers/../../../build/iso/beta/stage-proton" pinned.json pool/gaming checked-gaming
    unsquashfs -cat "$fs" usr/libexec/prismos-live/install-session | grep -F '"unshare", "--net"'
    unsquashfs -cat "$fs" usr/bin/install-prismos | grep -F 'unshare --net -- calamares'
    unsquashfs -d cache -no-progress "$fs" usr/share/prism-offline
    bash "$drivers/../../../build/offline/check-prebuilt.sh" cache/usr/share/prism-offline "$key"
    # Settings can be unpacked again after stage.sh. Check the final consumers
    # of the cache as well as the package version in the cache itself.
    for helper in settings-graphics-driver nvidia_channel.py; do
        unsquashfs -cat "$fs" "usr/libexec/prismos/$helper" | cmp "$drivers/$helper" -
    done
    grep -Fxq squashfs-root/usr/share/prism-offline/supported-gpus.json paths
)
sha256sum "$iso"
