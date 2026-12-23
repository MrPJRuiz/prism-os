#!/bin/bash
# Root in the disposable guest can inspect the hardened PowerDevil process.
set -euo pipefail
user=${1:-live}
uid=$(id -u "$user")
session() {
    runuser -u "$user" -- env XDG_RUNTIME_DIR="/run/user/$uid" \
        DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" "$@"
}
test ! -e /opt/prism68
session systemctl --user is-active --quiet plasma-workspace-wayland.target
for service in org.kde.krunner org.kde.ksystemstats1 org.freedesktop.impl.portal.desktop.kde; do
    session busctl --user call org.freedesktop.DBus /org/freedesktop/DBus \
        org.freedesktop.DBus StartServiceByName su "$service" 0 >/dev/null
done
check() {
    local pid=$1 path
    path=$(readlink "/proc/$pid/exe")
    [[ $path == /usr/* && ${path##*/} == "$2" ]]
    grep -qF '/usr/lib/x86_64-linux-gnu/libQt6Core.so.6.11.2' "/proc/$pid/maps"
    echo "PASS $path"
}
check "$(pgrep -u "$uid" -f '^/usr/bin/startplasma-wayland( |$)')" startplasma-wayland
for unit in plasma-{kwin_wayland,plasmashell,kded6,powerdevil,ksmserver,krunner,gmenudbusmenuproxy,xembedsniproxy} \
    plasma-{kaccess,kactivitymanagerd,ksystemstats,xdg-desktop-portal-kde} prismos-session; do
    pid=$(session systemctl --user show "$unit.service" -p MainPID --value)
    case "$unit" in
        plasma-kwin_wayland)
            check "$pid" kwin_wayland_wrapper
            check "$(pgrep -P "$pid" -x kwin_wayland)" kwin_wayland ;;
        plasma-powerdevil) check "$pid" org_kde_powerdevil ;;
        plasma-plasmashell)
            check "$pid" plasmashell
            for module in Tasks/libprismtasks Devices/libprismdevices; do
                grep -qF "/qt6/qml/Prism/$module.so" "/proc/$pid/maps"
            done ;;
        *) check "$pid" "${unit#plasma-}" ;;
    esac
done
test -z "$(session systemctl --user --failed --no-legend)"
test -z "$(systemctl --failed --no-legend)"
# Ordering cycles can silently drop a job without leaving a failed unit.
session systemd-analyze --user verify --man=no default.target plasma-core.target
if test -f /usr/lib/systemd/user/prismos-cooler-faces.service; then
    test "$(session systemctl --user show prismos-cooler-faces.service -p StartLimitBurst --value)" = 4
fi
echo "PASS user service ordering and health"
