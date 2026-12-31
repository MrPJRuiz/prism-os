#!/bin/bash
# Layer the Still Light panel on the native Plasma 6.8 shell.
set -euo pipefail
root=$(realpath "${1:?staging root}")
src=/src/packages/prismos-branding/files
share=$root/usr/share
plasma=$share/plasma
widgets=$plasma/plasmoids
install -Dm644 "$src/lock-ui/LightGlass.qml" "$share/prismos/lock-ui/LightGlass.qml"
install -Dm644 "$src/still-light/discord.svg" "$share/prismos/still-light/discord.svg"
install -Dm644 "$src/applications/org.prismos.discordweb.desktop" "$share/applications/org.prismos.discordweb.desktop"
install -Dm644 "$src/applications/org.sysvoid.PrismSteam.desktop" "$share/applications/org.sysvoid.PrismSteam.desktop"
# Valve's package replaces this unowned setup entry with its native desktop
# file at first login. The launcher's storage ID never changes.
if [[ ! -e "$share/applications/steam.desktop" ]] || grep -qx 'Exec=/usr/libexec/prismos/prism-steam' "$share/applications/steam.desktop"; then
    sed '/^NoDisplay=/d; /^Exec=/s/$/ --bootstrap/' "$src/applications/org.sysvoid.PrismSteam.desktop" > "$share/applications/steam.desktop"
fi
# Plasma resolves the icon before the offline Steam package is configured.
# Use the same artwork as the installed client, including its small sizes.
if grep -q '^Exec=/usr/libexec/prismos/prism-steam' "$share/applications/steam.desktop"; then
    dpkg-deb --fsys-tarfile "$share"/prism-offline/repo/steam-launcher_*.deb |
        tar -x -C "$root" --wildcards './usr/share/icons/hicolor/*/apps/steam.png'
    gtk-update-icon-cache -ft "$share/icons/hicolor"
fi
install -Dm755 "$src/libexec/prism-steam" "$root/usr/libexec/prismos/prism-steam"
install -Dm755 /src/packages/prismos-proton/data/prismos-proton "$root/usr/bin/prismos-proton"
install -Dm644 "$src/xdg/prismosrc" "$root/etc/xdg/prismosrc"
install -Dm644 "$src/skel/.config/prismosrc" "$root/etc/skel/.config/prismosrc"
install -Dm644 "$src"/look-and-feel/contents/layouts/*js "$plasma/look-and-feel/org.prismos.desktop/contents/layouts/org.kde.plasma.desktop-layout.js"
cp -r "$src"/plasmoids/org.prismos.{sky,start} "$widgets/"
install -m644 "$src/plasmoids/org.prismos.tasks/contents/config/main.xml" "$widgets/org.prismos.tasks/contents/config/main.xml"
panel=$plasma/shells/org.kde.plasma.desktop/contents/views/Panel.qml
if ! grep -q 'Still.LightGlass' "$panel"; then
    sed -i '1iimport "file:///usr/share/prismos/lock-ui" as Still' "$panel"
    sed -i '/^            Rectangle {$/ {N;N;N;s/Rectangle {\n                visible: root.docked\n                anchors.fill: parent\n                color: UI.Style.taskbarDocked/Still.LightGlass {\n                visible: root.docked\n                anchors.fill: parent/;P;D;}' "$panel"
fi
grep -q 'Still.LightGlass' "$panel"
