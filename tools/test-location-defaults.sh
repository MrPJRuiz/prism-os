#!/bin/sh
# Run with KDE's kconfig tools, without touching the current account.
set -eu
XDG_CONFIG_HOME=$(mktemp -d)
export XDG_CONFIG_HOME
trap 'rm -f "$XDG_CONFIG_HOME/prismosrc" "$XDG_CONFIG_HOME/prism-online.ini"; rmdir "$XDG_CONFIG_HOME"' EXIT
defaults=$(dirname "$0")/../packages/prismos-desktop/files/location/location-defaults
sh "$defaults"
grep -qx 'Enabled=true' "$XDG_CONFIG_HOME/prismosrc"
test ! -e "$XDG_CONFIG_HOME/prism-online.ini"
printf '[Location]\nEnabled=false\n' > "$XDG_CONFIG_HOME/prismosrc"
printf '[General]\nwebSearch=false\n' > "$XDG_CONFIG_HOME/prism-online.ini"
sh "$defaults"
grep -qx 'Enabled=false' "$XDG_CONFIG_HOME/prismosrc"
grep -qx 'webSearch=false' "$XDG_CONFIG_HOME/prism-online.ini"
! grep -q localWeather "$XDG_CONFIG_HOME/prism-online.ini"
