#!/bin/bash
# Apply Still Light to a prepared native Beta 1702 staging root.
set -euo pipefail
root=$(realpath "${1:?staging root}")
saver=$(realpath "${2:?built PrismOS/ScreenSavers directory}")
grep -qx 'Suites: beta' "$root/etc/apt/sources.list.d/prismos.sources"
src=/src/packages/prismos-branding/files
share=$root/usr/share
plasma=$share/plasma
bash /src/packages/prismos-branding/tools/install-portraits.sh "$src/still-light/portraits" "$share/prismos"
install -m644 "$share/prismos/avatar-default-256.png" "$root/etc/skel/.face.icon"
# Update only the prebuilt live account in this image, preserving its UID.
if [[ -f "$root/home/live/.face.icon" && ! -L "$root/home/live/.face.icon" ]]; then
    cp "$root/etc/skel/.face.icon" "$root/home/live/.face.icon"
fi
install -m644 "$src"/sddm/prismos/Main.qml "$share/sddm/themes/prismos/"
install -m644 "$src"/sddm/prismos/components/PasswordPill.qml "$share/sddm/themes/prismos/components/"
install -m644 "$src"/lock-ui/{AccountDock,LocalWeather}.qml "$share/prismos/lock-ui/"
install -Dm644 -t "$share/prismos/still-light" "$src"/still-light/*.svg
install -m644 "$src"/xdg/{prismosrc,prismosedgewidgetsrc} "$root/etc/xdg/"
install -m644 "$src"/skel/.config/prismosrc "$root/etc/skel/.config/"
install -m644 "$src"/look-and-feel/contents/layouts/*js "$plasma/look-and-feel/org.prismos.desktop/contents/layouts/"
for item in org.prismos.topbar/contents/ui/bar/items/WeatherItem.qml org.prismos.start/contents/ui/StartButton.qml org.prismos.clock/contents/ui/ClockButton.qml org.prismos.tasks/contents/ui/Task.qml; do
    install -m644 "$src/plasmoids/$item" "$plasma/plasmoids/$item"
done
sed -i 's/org.kde.plasma.private.taskmanager/Prism.Tasks/g' "$plasma/plasmoids/org.prismos.tasks/contents/ui/Task.qml"
# Retain the native Plasma 6.8 panel and effects port.
panel=$plasma/shells/org.kde.plasma.desktop/contents/views/Panel.qml
sed -i 's/pillRadius: docked ? 0 : 20/pillRadius: docked ? 0 : Math.floor(pillHeight \/ 2)/;s/color: UI.Style.taskbarFloating/color: UI.Style.dark ? "#b30c1026" : "#cceff3ff"/;s/Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(46 \/ 255, 48 \/ 255, 52 \/ 255, 0.09)/Qt.rgba(1, 1, 1, 0.42) : Qt.rgba(0.2, 0.23, 0.32, 0.24)/' "$panel"
grep -q '#b30c1026' "$panel"
install -m644 "$saver"/{libprismosscreensavers.so,qmldir} "$root/usr/lib/x86_64-linux-gnu/qt6/qml/PrismOS/ScreenSavers/"
install -m644 /src/assets/backgrounds/prism-idle/*-4K.png "$share/wallpapers/PrismIdle/"
install -m644 "$src/wallpaper-metadata.json" "$share/wallpapers/PrismOS/metadata.json"
for img in "$share"/wallpapers/PrismOS/contents/images/*.jpg "$share"/wallpapers/PrismOS/contents/screenshot.jpg; do
    size=$(identify -format %wx%h "$img")
    convert "$share/wallpapers/PrismIdle/day-4K.png" -resize "$size^" -gravity East -extent "$size" -quality 92 "$img"
done
bash /src/build/iso/beta/still-light-boot.sh "$root" "${3:?media directory}"
bash /src/build/iso/beta/stage-taskbar.sh "$root"
python3 /src/build/iso/beta/check-still-light.py "$root" "$3"
