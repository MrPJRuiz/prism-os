#!/bin/bash
# In the multiarch builder, resolve optional packages from an installed PC inventory.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
inventory=$(realpath "${1:?dpkg status, package, version and architecture inventory}")
mkdir "${2:?new output directory}"
cd "$2"
while read -r digest filename; do
    IFS=_ read -r package version arch <<<"${filename%.deb}"
    if awk -v p="$package" -v a="$arch" '{sub(/\r$/, "")} $1=="installed" && $2==p && $4==a {found=1} END {exit !found}' "$inventory"; then
        apt-get download "$package:$arch=$version"
        printf '%s  %s\n' "$digest" "$filename" | sha256sum -c -
    fi
done <"$here/installed.sha256"
