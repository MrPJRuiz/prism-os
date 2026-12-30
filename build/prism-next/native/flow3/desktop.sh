#!/bin/bash
# Collect the rebuilt RC6 binaries and data into per-package overlays.
set -euo pipefail
src=/src/packages
test -s "$src/prismos-proton/data/pinned.json"
qml=usr/lib/x86_64-linux-gnu/qt6/qml/PrismOS
mkdir overlay
cd overlay
install -Dm644 "$src/prismos-proton/data/pinned.json" proton/usr/share/prismos-proton/pinned.json
install -Dm755 "$src/prismos-proton/data/prism-gaming-progress" proton/usr/libexec/prismos/prism-gaming-progress
install -Ds /tmp/ui-settings/prismos-settings settings/usr/bin/prismos-settings
install -Ds /tmp/ui-installs/prismos-installs installs/usr/libexec/prismos/prismos-installs
install -Dm755 "$src/prismos-settings/data/anticheat-check" settings/usr/libexec/prismos/anticheat-check
install -Dm755 "$src/prismos-settings/data/settings-anticheat" settings/usr/libexec/prismos/settings-anticheat
install -Dm755 "$src/prismos-settings/data/updates-background" settings/usr/libexec/prismos/updates-background
unit=settings/usr/lib/systemd/system
install -Dm644 "$src/prismos-settings/data/prismos-boot-report.service" "$unit/prismos-boot-report.service"
mkdir -p "$unit/multi-user.target.wants"
ln -s ../prismos-boot-report.service "$unit/multi-user.target.wants/"
install -Ds /tmp/ui-files/prismos-files files/usr/bin/prismos-files
install -Ds /tmp/ui-setup/prismos-setup-helper setup/usr/libexec/prismos/prismos-setup-helper
install -Ds /renew/welcome/prismos-welcome welcome/usr/bin/prismos-welcome
install -Ds /tmp/qtu/qml/PrismOS/UI/libprismosui.so ui/$qml/UI/libprismosui.so
install -Ds /tmp/saver/build/module/PrismOS/ScreenSavers/libprismosscreensavers.so shell/$qml/ScreenSavers/libprismosscreensavers.so
install -Dm644 "$src"/prismos-shell/screensaver/module/Midnight* -t shell/usr/share/prismos/screensavers
# The archived Settings package predates the signed NVIDIA package cache.
install -Dm755 "$src"/prismos-settings/data/{settings-users,settings-steam,settings-graphics-driver,nvidia_channel.py} -t settings/usr/libexec/prismos
install -Dm755 "$src"/prismos-report/data/guide-on-desktop -t report/usr/libexec/prismos
install -Dm644 "$src"/prismos-report/data/org.prismos.guide.desktop -t report/usr/share/applications
install -Dm644 "$src"/prismos-report/data/prismos-guide.svg -t report/usr/share/icons/hicolor/scalable/apps
install -Dm755 "$src"/prismos-desktop/files/prism-chromium-profile -t desktop/usr/libexec/prismos
install -Dm644 "$src"/prismos-desktop/files/chromium.d/prism-desktop -t desktop/etc/chromium.d
install -Dm644 "$src"/prismos-branding/files/xdg/{prismosrc,prismosedgewidgetsrc,powerdevilrc} -t branding/etc/xdg
install -Dm644 "$src"/prismos-branding/files/skel/.config/prismos/security-ignored -t branding/etc/skel/.config/prismos
phone=plasmoids/org.prismos.phone/contents/ui
install -Dm644 "$src"/prismos-branding/files/$phone/{main,Flyout}.qml -t branding/usr/share/plasma/$phone
