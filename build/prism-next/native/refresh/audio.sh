#!/bin/bash
# Run as the live user in a VM with an emulated sound device.
set -euo pipefail
systemctl --user is-active pipewire.service pipewire-pulse.service wireplumber.service
wpctl inspect @DEFAULT_AUDIO_SINK@ | grep -F 'Audio/Sink'
wpctl inspect @DEFAULT_AUDIO_SOURCE@ | grep -F 'Audio/Source'
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
ffmpeg -v error -f lavfi -i sine=frequency=440 -t 1 tone.wav
timeout 10 pw-play tone.wav
# Only record from the dummy device of the offline VM.
status=0
timeout -s INT -k 2 2 pw-record test.wav || status=$?
test "$status" -eq 124
test "$(stat -c %s test.wav)" -gt 4096
ffmpeg -v error -xerror -i test.wav -f null -
echo "PASS playback and capture on virtual audio hardware"
