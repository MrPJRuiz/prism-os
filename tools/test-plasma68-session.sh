#!/bin/bash
# Run as the desktop user after login on a Beta Wayland test machine.
set -euo pipefail
bin=/opt/prism68/bin
fail() { echo "$*" >&2; exit 1; }
property() { systemctl --user show "$1.service" -p "$2" --value; }

systemctl --user is-active --quiet plasma-workspace-wayland.target || fail "No Wayland session"
# Trigger the same on-demand activation as a desktop client.
for service in org.kde.krunner org.kde.ksystemstats1 org.freedesktop.impl.portal.desktop.kde; do
    busctl --user call org.freedesktop.DBus /org/freedesktop/DBus \
        org.freedesktop.DBus StartServiceByName su "$service" 0 >/dev/null
done

check_process() {
    local pid=$1 name=$2
    [[ $pid -gt 0 && $(readlink "/proc/$pid/exe") == "$bin/$name" ]] ||
        fail "$name is missing or running outside $bin (PID $pid)"
    grep -qF '/opt/prism68/lib/libQt6Core.so.6.12.1' "/proc/$pid/maps" ||
        fail "$name is missing the private Qt runtime"
    if grep -E ' /(usr/)?lib[^ ]*/lib(Qt6|KF6)' "/proc/$pid/maps"; then
        fail "$name loaded system Qt or Frameworks libraries"
    fi
    echo "PASS $name ($pid)"
}

check_process "$(pgrep -u "$UID" -f "^$bin/startplasma-wayland( |$)")" startplasma-wayland
for unit in plasma-{kwin_wayland,plasmashell,kded6,powerdevil,ksmserver,krunner,gmenudbusmenuproxy,xembedsniproxy} \
    plasma-{kaccess,kactivitymanagerd,ksystemstats,xdg-desktop-portal-kde} prismos-session; do
    name=${unit#plasma-}
    case $unit in
        plasma-kwin_wayland) name=kwin_wayland_wrapper;;
        plasma-powerdevil) name=org_kde_powerdevil;;
    esac
    check_process "$(property "$unit" MainPID)" "$name"
done
check_process "$(pgrep -P "$(property plasma-kwin_wayland MainPID)" -x kwin_wayland)" kwin_wayland

# Restore is allowed to fail by systemd, so check its actual exit status.
for unit in plasma-ksplash plasma-restoresession; do
    name=ksplashqml
    if [[ $unit == plasma-restoresession ]]; then name=qdbus6; fi
    [[ $(property "$unit" ExecStart) == *"path=$bin/$name "* &&
       $(property "$unit" ExecMainExitTimestampMonotonic) -gt 0 &&
       $(property "$unit" Result) == success &&
       $(property "$unit" ExecMainStatus) == 0 ]] || fail "$unit did not complete successfully"
    echo "PASS $unit"
done
