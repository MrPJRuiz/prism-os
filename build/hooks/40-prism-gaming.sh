# Fresh rootfs only. Never reset a user's choices on package upgrades.
set -eu
case "$(cat /etc/wildos/protection-level 2>/dev/null || true)" in
    strict|maximum) exit 0 ;;
esac
test -x /usr/bin/gamemoded
test ! -L /etc/skel/.config/systemd/user/gamemoded.service
mkdir -p /etc/default/grub.d /etc/udev/rules.d /etc/polkit-1/rules.d /etc/modules-load.d
touch /run/prism-image-build
trap 'rm -f /run/prism-image-build' EXIT
/usr/libexec/wildos/settings-32bit image-defaults
/usr/libexec/wildos/settings-anticheat image-defaults
test -e /etc/polkit-1/rules.d/50-wildos-gamemode.rules
test -e /etc/udev/rules.d/60-steam-input.rules

# Only fresh images request automatic setup. These markers are not conffiles,
# so package upgrades cannot re-arm it after somebody removes Steam.
test -x /usr/libexec/wildos/settings-steam
test -x /usr/libexec/wildos/prism-first-steam
test -x /usr/libexec/wildos/prism-first-eac
test -x /usr/libexec/wildos/settings-game-ready
install -Dm644 /dev/null /etc/wildos/prism-eac-pending
install -Dm644 /dev/null /etc/wildos/prism-steam-pending
install -Dm644 /dev/null /etc/skel/.config/prism-proton-pending
