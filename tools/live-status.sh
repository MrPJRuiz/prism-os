#!/bin/sh
# Run on the live console with sudo sh. Only display results on this tty.
set -eu
export LC_ALL=C SYSTEMD_COLORS=0
if ! grep -Eq '(^| )rd.live.image( |$)' /proc/cmdline; then
    echo 'Run from the Prism OS USB.'
    exit 1
fi
echo "Prism USB  |  $(uname -r)  |  $(cut -d. -f1 /proc/uptime)s"
echo 'Pending startup jobs'
systemctl list-jobs --no-legend --no-pager | head -6
echo 'Display manager'
systemctl show sddm -p ActiveState -p SubState -p Result -p NRestarts
echo 'Graphics devices and connected outputs'
for card in /sys/class/drm/card[0-9]*; do
    if [ -L "$card/device/driver" ]; then
        echo "${card##*/} $(basename "$(readlink "$card/device/driver")")"
    elif [ -r "$card/status" ] && [ "$(cat "$card/status")" = connected ]; then
        echo "${card##*/} connected"
    fi
done
echo 'Session processes'
ps -eo comm= | grep -E '^(kwin_wayland|sddm|calamares|plasmashell|install-prismos)' || :
echo 'Recent display messages'
journalctl -b --no-pager -o cat -n 8 _COMM=sddm _COMM=kwin_wayland _COMM=calamares | cut -c1-105
tail -n 6 /home/live/.local/share/sddm/wayland-session.log 2>/dev/null | cut -c1-105
