#!/bin/bash
# Validate the staged Beta cache before sealing the ISO. Only public keys needed.
set -euo pipefail
base=${1:?offline directory}
key=${2:?archive public key}
here=$(cd "$(dirname "$0")" && pwd)
tools=$here/../../packages/prismos-settings/data
version=$(python3 -I "$tools/nvidia_channel.py" version latest)
test "$(cat "$base/driver-version")" = "$version"
test -s "$base/supported-gpus.json"
test ! -e "$base/nvidia"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
sqv --keyring "$key" --cleartext --output "$work/signed" "$base/repo/InRelease"
cd "$base/repo"
awk '/^SHA256:/{getline; if ($3=="Packages") print $1"  Packages"}' "$work/signed" | sha256sum -c -
# Match every indexed artifact to disk, including dependencies.
awk '/^Filename: /{name=$2} /^SHA256: /{print $2"  "name}' Packages | sha256sum --quiet -c -
while read -r hash template; do
    case "$template" in libxnvctrl0_*) continue ;; esac
    name=${template%%_*}
    arch=${template##*_}
    file=${name}_$version-0prism1_$arch
    grep -Fxq "Filename: ./$file" Packages
    test "$(dpkg-deb -f "$file" Package)" = "$name"
    test "$(dpkg-deb -f "$file" Version)" = "$version-0prism1"
    test "$(dpkg-deb -f "$file" Architecture)" = "${arch%.deb}"
    test ! -e "$template"
done < "$tools/nvidia-templates.sha256"
