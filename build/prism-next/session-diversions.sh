#!/bin/sh
set -eu
case "$DPKG_MAINTSCRIPT_NAME:$1" in
    preinst:install|preinst:upgrade) action=--add ;;
    postrm:remove|postrm:abort-install) action=--remove ;;
    postrm:abort-upgrade|postrm:upgrade)
        dpkg --compare-versions "$2" lt 6.8.4-1+prism31 || exit 0
        action=--remove ;;
    *) exit 0 ;;
esac
for file in /usr/share/dbus-1/services/org.kde.Shutdown.service \
    /usr/share/dbus-1/services/org.kde.LogoutPrompt.service \
    /usr/lib/x86_64-linux-gnu/libexec/plasma-fallback-session-restore; do
    dpkg-divert --package prism-plasma68 "$action" --rename \
        --divert "$file.distrib" "$file"
done
