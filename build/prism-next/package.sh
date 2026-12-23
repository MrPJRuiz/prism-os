#!/bin/bash
set -euo pipefail
cd /work
test -x pkg/opt/prism68/bin/plasmashell
python3 /src/tools/check-prism-ui.py pkg/opt/prism68/lib/qt6/qml/PrismOS/UI
chmod 755 pkg/opt/prism68
# Refresh the notification handlers even when reusing a staged SDK.
clock=prismos-branding/files/plasmoids/org.prismos.clock/contents/ui
panel=pkg/opt/prism68/share/plasma/plasmoids/org.prismos.clock/contents/ui
install -m644 /src/packages/"$clock"/{main,NotificationItem}.qml "$panel/"
install -m644 /src/packages/"$clock"/NotificationTargets.js "$panel/"
awk -v file="a/$clock/main.qml" '/^diff --git / { selected = ($3 == file) } selected' /src/build/prism-next/shell.patch |
    patch --batch --fuzz=0 "$panel/main.qml"
grep -q 'PlasmaClock.Clock' "$panel/main.qml"
install -Dm644 /src/packages/prismos-branding/files/look-and-feel/contents/logout/{Logout.qml,PowerButton.qml,timer.js} \
    -t pkg/opt/prism68/share/plasma/look-and-feel/org.prismos.desktop/contents/logout
install -Dm644 /src/packages/prismos-branding/files/look-and-feel/contents/splash/Splash.qml \
    pkg/opt/prism68/share/plasma/look-and-feel/org.prismos.desktop/contents/splash/Splash.qml
mkdir -p pkg/{DEBIAN,etc/xdg/plasma-workspace/env,usr/lib/systemd/user}
# SDK libraries dlopen these non-multiarch paths. Debian uses separate multiarch directories.
mkdir -p pkg/usr/lib/kf6 pkg/usr/share
for item in gbm dri spa-0.2 pipewire-0.3 prismos-session kwin_dialog_helper kwin_killer_helper kwin_eis_prompter kscreenlocker_greet kscreenlocker_worker kf6/{kioworker,kioexec,kiod6,kconf_update}; do
    test -e "pkg/opt/prism68/lib/$item"
    ln -s "/opt/prism68/lib/$item" "pkg/usr/lib/$item"
done
# The private libgbm searches /usr/lib/gbm (linked above). Follow the
# driver's version-independent Debian link only for NVIDIA. It is expected
# to be absent on Nouveau and after a driver rollback.
ln -s /usr/lib/x86_64-linux-gnu/gbm/nvidia-drm_gbm.so pkg/opt/prism68/lib/gbm/nvidia-drm_gbm.so
ln -s /opt/prism68/share/xkeyboard-config-2 pkg/usr/share/xkeyboard-config-2
ln -s /opt/prism68/bin/plasma-setup-xwayland pkg/usr/lib/plasma-setup-xwayland
# Give the portal valid desktop IDs for the two background services.
cat >>pkg/opt/prism68/share/applications/org.kde.kded6.desktop <<'EOF'
Exec=/opt/prism68/bin/kded6
EOF
mkdir -p pkg/usr/share/applications
cat >pkg/usr/share/applications/org.kde.org_kde_powerdevil.desktop <<'EOF'
[Desktop Entry]
Name=Power Management
Type=Application
Exec=/opt/prism68/bin/org_kde_powerdevil
Icon=preferences-system-power-management
NoDisplay=true
EOF
cat >pkg/DEBIAN/control <<EOF
Package: prism-plasma68
Version: 6.8.4-1+prism30
Architecture: amd64
Maintainer: Prism OS <build@prism.invalid>
Depends: prismos-ui (>= 0.1.87), plasma-workspace, kwin-wayland, libpam0g
Installed-Size: $(du -sk pkg/opt | cut -f1)
Description: Prism experimental Wayland desktop with private Qt and KDE libraries
EOF
cat >pkg/etc/xdg/plasma-workspace/env/zz-prism68.sh <<'EOF'
export PATH="/opt/prism68/bin:$PATH"
export XDG_DATA_DIRS="/opt/prism68/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
EOF
for unit in plasma-{kwin_wayland,plasmashell,kded6,powerdevil,ksmserver,ksplash,krunner,gmenudbusmenuproxy,xembedsniproxy,restoresession} prismos-session; do
    prefix=
    case $unit in
        plasma-kwin_wayland) cmd='kwin_wayland_wrapper --xwayland';;
        plasma-plasmashell) cmd='plasmashell --no-respawn';;
        plasma-powerdevil) cmd=org_kde_powerdevil;;
        plasma-kded6) cmd=kded6;;
        plasma-ksplash) cmd=ksplashqml;;
        plasma-krunner) cmd='krunner --daemon';;
        plasma-ksmserver|plasma-gmenudbusmenuproxy|plasma-xembedsniproxy) cmd=${unit#plasma-};;
        plasma-restoresession)
            prefix=-
            cmd='qdbus6 org.kde.ksmserver /KSMServer org.kde.KSMServerInterface.restoreSession';;
        prismos-session) cmd=prismos-session;;
        *) exit 1;;
    esac
    test -x "pkg/opt/prism68/bin/${cmd%% *}"
    dir="pkg/usr/lib/systemd/user/$unit.service.d"
    mkdir -p "$dir"
    cat >"$dir/90-prism.conf" <<EOF
[Service]
Environment=LIBINPUT_QUIRKS_DIR=/opt/prism68/share/libinput
ExecStart=
ExecStart=${prefix}/opt/prism68/bin/$cmd
EOF
done
dpkg-deb --root-owner-group -Zzstd -z2 --build pkg /out/prism-plasma68.deb
