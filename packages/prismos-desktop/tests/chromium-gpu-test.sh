#!/bin/sh
# Checks which graphics cards prism-chromium-gpu turns Brave's acceleration off for,
# against made-up /sys trees.

set -eu

here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# card <tree> <number> <driver> <device id> <connector status>
card() {
    dir=$tmp/$1/class/drm/card$2
    mkdir -p "$dir/device" "$dir/card$2-DP-1" "$tmp/$1/drivers/$3"
    ln -s "$tmp/$1/drivers/$3" "$dir/device/driver"
    echo "$4" > "$dir/device/device"
    echo "$5" > "$dir/card$2-DP-1/status"
}

expect() {
    got=$(sh "$here/../files/prism-chromium-gpu" "$tmp/$1")
    [ "$got" = "$2" ] || { echo "prism-chromium-gpu: $1 gave $got, not $2" >&2; exit 1; }
}

card macmini 0 radeon 0x6741 connected
expect macmini off
card cedar 0 radeon 0x68f9 disconnected
expect cedar off
card sumo 0 radeon 0x964a connected
expect sumo off
card turks-rebrand 0 radeon 0x6841 connected
expect turks-rebrand off
# Older (HD 4850), Cayman (HD 6970) and newer (HD 7770) cards.
card rv770 0 radeon 0x9442 connected
expect rv770 on
card cayman 0 radeon 0x6718 connected
expect cayman on
card verde 0 radeon 0x683d connected
expect verde on
card amdgpu 0 amdgpu 0x73bf connected
expect amdgpu on
# A laptop whose panel is on the Intel chip draws there.
card laptop 0 i915 0x0116 connected
card laptop 1 radeon 0x6760 disconnected
expect laptop on
card desktop 0 i915 0x0412 disconnected
card desktop 1 radeon 0x6779 connected
expect desktop off
card nouveau 0 nouveau 0x17c8 connected
expect nouveau off
card nvidia 0 nvidia 0x17c8 connected
expect nvidia on
