#!/bin/bash
# Run in a disposable SDK container, emitting a tar stream on stdout.
set -euo pipefail
stage=${1:-/sdk-stage}
r=$(mktemp -d)
trap 'rm -rf "$r"' EXIT
for spec in plasma-workspace:6.8.4 kwin:6.8.4 qt6-base:6.12.1 kcoreaddons:6.33.0 powerdevil:6.8.4 \
    plasma-desktop:6.8.4 kactivitymanagerd:6.8.4 ksystemstats:6.8.4 xdg-desktop-portal-kde:6.8.4 \
    ocean-sound-theme:6.8.4; do
    [[ $(pacman -Q "${spec%:*}") == "${spec%:*} ${spec#*:}-"* ]]
done
mkdir -p "$r"/{bin,lib/qt6,share}
cd /usr
pacman -Qkk ocean-sound-theme >&2
mkdir -p "$r/share/sounds"
cp -a share/sounds/ocean "$r/share/sounds/"
cp -a lib/*.so* lib/pulseaudio/libpulsecommon*.so lib/{dri,gbm,spa-0.2,pipewire-0.3,kf6,kwin_*,kscreenlocker_greet,kscreenlocker_worker,ossl-modules,libproxy} "$r/lib/"
cp -a lib/qt6/{plugins,qml,QtWebEngineProcess} "$r/lib/qt6/"
cp -a share/{xkeyboard-config-2,libinput,qt6,licenses,plasma,plasma5support,kwin,kf6,kio*,knotifications6,kxmlgui5,krunner} "$r/share/"
cp -a lib/plasma-setup-xwayland lib/org_kde_powerdevil "$r/bin/"
cp -a bin/{kwin_wayland*,plasmashell,kbuildsycoca6,kreadconfig6,kwriteconfig6,kded6,kstart,kquitapp6} "$r/bin/"
cp -a bin/{ksmserver,ksplashqml,krunner,gmenudbusmenuproxy,xembedsniproxy} "$r/bin/"
cp -a bin/{startplasma-wayland,plasma-shutdown,kaccess,ksystemstats} "$r/bin/"
cp -a lib/{kactivitymanagerd,xdg-desktop-portal-kde,ksmserver-logout-greeter,plasma-fallback-session-save,plasma-fallback-session-restore} "$r/bin/"
cp -a lib/plasma-sourceenv.sh "$r/lib/"
cp -L lib/qt6/bin/qtpaths "$r/bin/qtpaths6"
cp -L lib/qt6/bin/qdbus "$r/bin/qdbus6"
# A reused SDK may have a desktop installed outside pacman. Start with
# distribution-owned plugins and data, then overlay only the current build.
pacman -Qql > "$r/vendor-files"
python3 - "$r" <<'PY'
import os
from pathlib import Path
import sys

root = Path(sys.argv[1])
manifest = root / "vendor-files"
owned = set(manifest.read_text().splitlines())
manifest.unlink()
if "/usr/bin/plasmashell" not in owned:
    sys.exit("Incomplete SDK package database")
for folder in ("lib/qt6/plugins", "lib/qt6/qml", "share/plasma", "share/kwin"):
    for base, dirs, files in os.walk(root / folder, topdown=False):
        for name in files + dirs:
            item = Path(base) / name
            if item.is_symlink() or not item.is_dir():
                if "/usr/" + str(item.relative_to(root)) not in owned:
                    item.unlink()
            elif not any(item.iterdir()):
                item.rmdir()
PY
cp -a "$stage/usr/bin/." "$r/bin/"
cp -a "$stage/usr/lib/"{qt6,prismos,prismos-session} "$r/lib/"
cp -a "$stage/usr/share/"{plasma,kwin,aurorae,prismos-ui} "$r/share/"
# An incremental SDK stage may still contain an older quick settings panel.
# Keep the 6.8-specific PowerBackend from shell.patch.
quick=share/plasma/plasmoids/org.prismos.quicksettings/contents/ui
for qml in AddressBanner Banner Icons main NetworkBackend TrayButton WifiPage Flyout; do
    install -m644 "/src/packages/prismos-branding/files/plasmoids/org.prismos.quicksettings/contents/ui/$qml.qml" "$r/$quick/"
done
# prismos-branding owns Start in both locations so it can update independently.
rm -rf -- "${r:?}/share/plasma/plasmoids/org.prismos.start"
rm -f -- "$r/share/plasma/plasmoids/org.prismos.tray/contents/ui/TrayIcon.qml"
rm -rf -- "${r:?}/share/plasma/look-and-feel/org.prismos.desktop/contents/lockscreen"
# The component packages own these files from Beta 1679 onwards.
rm -f -- "$r/bin/"prismos-{settings,welcome,auto-theme} \
    "$r/share/plasma/wallpapers/org.kde.image/contents/ui/main.qml"
mkdir -p "$r/share/applications"
cp share/applications/org.kde.kded6.desktop "$r/share/applications/"
pacman -Q > "$r/sdk-versions"
cd "$r"
for dir in bin lib lib/kf6 lib/qt6; do
cat > "$dir/qt.conf" <<'EOF'
[Paths]
Prefix=/opt/prism68
ArchData=lib/qt6
Libraries=lib
Plugins=lib/qt6/plugins
QmlImports=lib/qt6/qml
LibraryExecutables=lib/qt6
Binaries=bin
Data=share/qt6
Translations=share/qt6/translations
EOF
done
for exe in bin/* lib/kwin_* lib/kscreenlocker_greet lib/kscreenlocker_worker lib/kf6/* lib/qt6/QtWebEngineProcess; do
    [[ -f $exe && -x $exe ]] || continue
    patchelf --print-interpreter "$exe" >/dev/null 2>&1 || continue
    patchelf --set-interpreter /opt/prism68/lib/ld-linux-x86-64.so.2 --force-rpath --set-rpath /opt/prism68/lib:/opt/prism68/lib/prismos "$exe"
done
# The worker must authenticate against Debian's PAM stack and module directory.
patchelf --replace-needed libpam.so.0 /usr/lib/x86_64-linux-gnu/libpam.so.0 lib/kscreenlocker_worker
# Use the 6.8 lock UI in the private shell, leaving the Debian shell unchanged.
locker=share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen/LockScreen.qml
sed -i 's|file:///usr/share/plasma/look-and-feel/org.prismos.desktop|file:///opt/prism68/share/plasma/look-and-feel/org.prismos.desktop|' "$locker"
grep -q 'file:///opt/prism68/share/plasma/look-and-feel/org.prismos.desktop' "$locker"
find lib -type f -name '*.so*' -print0 | xargs -0 -P8 -n64 bash -c '
    for file do
        if [[ -n $(patchelf --print-rpath "$file" 2>/dev/null) ]]; then
            patchelf --force-rpath --set-rpath /opt/prism68/lib:/opt/prism68/lib/libproxy:/opt/prism68/lib/prismos "$file" || exit 1
        fi
    done' _
tar -cf - .
