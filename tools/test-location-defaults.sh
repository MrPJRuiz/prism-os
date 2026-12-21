#!/bin/sh
# Run with KDE's kconfig tools, without touching the current account.
set -eu
XDG_CONFIG_HOME=$(mktemp -d)
export XDG_CONFIG_HOME
trap 'rm -f "$XDG_CONFIG_HOME/wildosrc" "$XDG_CONFIG_HOME/prism-online.ini"; rmdir "$XDG_CONFIG_HOME"' EXIT
defaults=$(dirname "$0")/../packages/wildos-desktop/files/location/location-defaults
sh "$defaults"
grep -qx 'Enabled=true' "$XDG_CONFIG_HOME/wildosrc"
grep -qx 'localWeather=true' "$XDG_CONFIG_HOME/prism-online.ini"
printf '[Location]\nEnabled=false\n' > "$XDG_CONFIG_HOME/wildosrc"
printf '[General]\nwebSearch=false\n' > "$XDG_CONFIG_HOME/prism-online.ini"
sh "$defaults"
grep -qx 'Enabled=false' "$XDG_CONFIG_HOME/wildosrc"
grep -qx 'webSearch=false' "$XDG_CONFIG_HOME/prism-online.ini"
grep -qx 'localWeather=true' "$XDG_CONFIG_HOME/prism-online.ini"
printf '[General]\nlocalWeather=false\n' > "$XDG_CONFIG_HOME/prism-online.ini"
sh "$defaults"
grep -qx 'localWeather=false' "$XDG_CONFIG_HOME/prism-online.ini"
