#!/bin/bash
# Run from the checkout. All paths below the heredoc belong to a disposable container.
set -eu
docker run --rm -i --network none -v "$PWD:/src:ro" wildos-builder bash -es <<'CONTAINER'
set -eu
helper=/usr/libexec/wildos/settings-32bit
install -Dm755 /src/packages/wildos-settings/data/settings-32bit "$helper"
anti=/usr/libexec/wildos/settings-anticheat
install -Dm755 /src/packages/wildos-settings/data/settings-anticheat "$anti"
for script in wildos-settings/data/settings-steam wildos-settings/data/settings-game-ready \
              wildos-proton/data/prism-first-steam wildos-proton/data/prism-first-eac; do
    install -Dm755 "/src/packages/$script" "/usr/libexec/wildos/${script##*/}"
done
if "$anti" image-defaults; then exit 1; fi
mkdir -p /etc/wildos /etc/sysctl.d /usr/share/wildos/{steam-devices,gamemode}
touch /usr/share/wildos/steam-devices/60-steam-input.rules
touch /usr/share/wildos/gamemode/50-wildos-gamemode.rules
ln -sf /bin/true /usr/bin/gamemoded
for tool in sysctl update-grub modprobe dracut; do
    ln -sf /bin/true /usr/local/bin/$tool
done
hook=/src/build/hooks/40-prism-gaming.sh
if "$helper" image-defaults; then exit 1; fi
for mode in strict maximum; do
    echo "$mode" > /etc/wildos/protection-level
    bash -euo pipefail "$hook"
    test ! -e /etc/default/grub.d/90_wildos_anticheat.cfg
    test ! -e /etc/wildos/32bit
    test ! -e /etc/wildos/prism-eac-pending
    if "$helper" on; then exit 1; fi
done
echo standard >/etc/wildos/protection-level
bash -euo pipefail "$hook"
test -f /etc/wildos/prism-eac-pending
test ! -e /run/prism-image-build
GRUB_CMDLINE_LINUX='quiet intel_iommu=on,igfx_off'
GRUB_CMDLINE_LINUX_DEFAULT=''
. /etc/default/grub.d/90_wildos_anticheat.cfg
test "$GRUB_CMDLINE_LINUX" = 'quiet intel_iommu=on'
grep -q "iommu.passthrough=0 intel_iommu=on sysctl.kernel.kexec_load_disabled=1" <<< "$GRUB_CMDLINE_LINUX_DEFAULT"
grep -qx on /etc/wildos/32bit
grep -qx ntsync /etc/modules-load.d/wildos-ntsync.conf
GRUB_CMDLINE_LINUX='quiet ia32_emulation=0 vdso32=0 other=1'
. /etc/default/grub.d/41_wildos_32bit.cfg
test "$GRUB_CMDLINE_LINUX" = 'quiet other=1'
"$helper" off
"$helper" devices
test ! -e /etc/wildos/32bit
test ! -L /etc/polkit-1/rules.d/50-wildos-gamemode.rules
test ! -L /etc/udev/rules.d/60-steam-input.rules
"$helper" on
test -e /etc/polkit-1/rules.d/50-wildos-gamemode.rules
test -e /etc/udev/rules.d/60-steam-input.rules
echo "Passed gaming image defaults, protection modes, disable and re-enable"
CONTAINER
