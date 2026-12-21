#!/bin/bash
# Run from the checkout. All paths below the heredoc belong to a disposable container.
set -eu
docker run --rm -i --network none -v "$PWD:/src:ro" prismos-builder bash -es <<'CONTAINER'
set -eu
helper=/usr/libexec/prismos/settings-32bit
install -Dm755 /src/packages/prismos-settings/data/settings-32bit "$helper"
anti=/usr/libexec/prismos/settings-anticheat
install -Dm755 /src/packages/prismos-settings/data/settings-anticheat "$anti"
for script in prismos-settings/data/settings-steam prismos-settings/data/settings-game-ready \
              prismos-proton/data/prism-first-steam prismos-proton/data/prism-first-eac; do
    install -Dm755 "/src/packages/$script" "/usr/libexec/prismos/${script##*/}"
done
if "$anti" image-defaults; then exit 1; fi
mkdir -p /etc/prismos /etc/sysctl.d /usr/share/prismos/{steam-devices,gamemode}
touch /usr/share/prismos/steam-devices/60-steam-input.rules
touch /usr/share/prismos/gamemode/50-prismos-gamemode.rules
ln -sf /bin/true /usr/bin/gamemoded
for tool in sysctl update-grub modprobe dracut; do
    ln -sf /bin/true /usr/local/bin/$tool
done
hook=/src/build/hooks/40-prism-gaming.sh
if "$helper" image-defaults; then exit 1; fi
for mode in strict maximum; do
    echo "$mode" > /etc/prismos/protection-level
    bash -euo pipefail "$hook"
    test ! -e /etc/default/grub.d/90_prismos_anticheat.cfg
    test ! -e /etc/prismos/32bit
    test ! -e /etc/prismos/prism-eac-pending
    if "$helper" on; then exit 1; fi
done
echo standard >/etc/prismos/protection-level
bash -euo pipefail "$hook"
test -f /etc/prismos/prism-eac-pending
test ! -e /run/prism-image-build
GRUB_CMDLINE_LINUX='quiet intel_iommu=on,igfx_off'
GRUB_CMDLINE_LINUX_DEFAULT=''
. /etc/default/grub.d/90_prismos_anticheat.cfg
test "$GRUB_CMDLINE_LINUX" = 'quiet intel_iommu=on'
grep -q "iommu.passthrough=0 intel_iommu=on sysctl.kernel.kexec_load_disabled=1" <<< "$GRUB_CMDLINE_LINUX_DEFAULT"
grep -qx on /etc/prismos/32bit
grep -qx ntsync /etc/modules-load.d/prismos-ntsync.conf
GRUB_CMDLINE_LINUX='quiet ia32_emulation=0 vdso32=0 other=1'
. /etc/default/grub.d/41_prismos_32bit.cfg
test "$GRUB_CMDLINE_LINUX" = 'quiet other=1'
"$helper" off
"$helper" devices
test ! -e /etc/prismos/32bit
test ! -L /etc/polkit-1/rules.d/50-prismos-gamemode.rules
test ! -L /etc/udev/rules.d/60-steam-input.rules
"$helper" on
test -e /etc/polkit-1/rules.d/50-prismos-gamemode.rules
test -e /etc/udev/rules.d/60-steam-input.rules
echo "Passed gaming image defaults, protection modes, disable and re-enable"
CONTAINER
