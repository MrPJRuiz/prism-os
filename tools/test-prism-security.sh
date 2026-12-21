#!/bin/bash
# Run from the checkout. Keep simulated package lists and preferences isolated.
set -eu
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME="$work" XDG_CONFIG_HOME="$work" XDG_STATE_HOME="$work" XDG_RUNTIME_DIR="$work" PATH="$work:$PATH"
sed "s|/var/lib/apt|$work/apt|g; s|/proc/cmdline|$work/cmdline|g" packages/prismos-branding/files/libexec/security-status > "$work/status"
cd "$work"
touch cmdline
printf '#!/bin/sh\nexit 0\n' > apt-get
chmod +x apt-get
sh status ignore encryption
sh status | grep -qx 'ignored=encryption'
sh status unignore encryption
sh status | grep -qx 'ignored='
sh status | grep -qx 'updates=unknown'
date +%s > prismos/updates-checked
sh status | grep -qx 'updates=current'
printf '#!/bin/sh\nexit 1\n' > apt-get
mkdir err
XDG_RUNTIME_DIR="$work/err" sh status | grep -qx 'updates=unknown'
printf '#!/bin/sh\necho "Inst pkg [1] (2 Debian-Security:13/stable-security [amd64])"\n' > apt-get
XDG_RUNTIME_DIR="$work/err" sh status | grep -qx 'updates=waiting'
echo 'Passed encryption preferences, successful and failed refreshes, and pending security updates'
