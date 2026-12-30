#!/bin/bash
# Render the same transparent circular artwork for software and GPU sessions.
set -euo pipefail
src=${1:?portrait directory}
dest=${2:?Prism shared data directory}
install -d "$dest/avatars"
for icon in "$src"/*.svg; do
    name=$(basename "$icon" .svg)
    if [[ $name == Prism ]]; then
        rsvg-convert -w 512 -h 512 "$icon" -o "$dest/avatar-default.png"
        rsvg-convert -w 256 -h 256 "$icon" -o "$dest/avatar-default-256.png"
    else
        rsvg-convert -w 512 -h 512 "$icon" -o "$dest/avatars/$name.png"
    fi
done
