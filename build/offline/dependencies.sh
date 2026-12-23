#!/bin/bash
# Use a disposable Debian 13 builder with a copy of the ISO dpkg status,
# its prismos-newer preferences and Valve and NVIDIA archive keyrings.
set -euo pipefail
: "${1:?kernel release}" "${2:?absolute payload directory}"
[[ -f /.dockerenv && $2 = /* && -f /tmp/status && -s /tmp/nvidia-debian13.gpg ]]
dpkg --add-architecture i386
cat > /tmp/prism.list <<'LIST'
deb https://deb.debian.org/debian trixie main contrib non-free non-free-firmware
deb https://deb.debian.org/debian trixie-updates main contrib non-free non-free-firmware
deb https://deb.debian.org/debian-security trixie-security main contrib non-free non-free-firmware
deb https://deb.debian.org/debian trixie-backports main
deb [signed-by=/usr/share/keyrings/steam.gpg] https://repo.steampowered.com/steam/ stable steam
deb [arch=amd64 signed-by=/tmp/nvidia-debian13.gpg] https://developer.download.nvidia.com/compute/cuda/repos/debian13/x86_64/ /
LIST
cat >/etc/apt/apt.conf.d/99prism <<'CONF'
Dir::Etc::sourcelist "/tmp/prism.list";
Dir::Etc::sourceparts "-";
Dir::State::status "/tmp/status";
APT::Architectures { "amd64"; "i386"; };
CONF
apt-get --error-on=any update
mkdir -p "$2/debs"
apt=(apt-get -o Dir::Cache::archives="$2/debs" --download-only -y install)
headers=(linux-headers-amd64 "linux-headers-$1" dkms mokutil libnvidia-egl-gbm1 libnvidia-egl-gbm1:i386 libnvidia-egl-wayland1 libnvidia-egl-wayland1:i386)
if [[ ${PRISMOS_PACKAGES_CHANNEL:-stable} == beta ]]; then
    mapfile -t gaming < <(awk '{print $1 "=" $2}' /src/build/offline/beta-gaming.tsv)
    headers+=("${gaming[@]}")
fi
"${apt[@]}" steam-launcher steam-libs-amd64 steam-libs-i386:i386 libc6:i386 libegl1:i386 libgbm1:i386 libgl1-mesa-dri:i386 mesa-vulkan-drivers:i386 "${headers[@]}"
# Resolve dependencies against Prism's actual driver packages. The ISO
# ships the finished packages. DKMS still builds and signs on the target.
cd "$(mktemp -d)"
cp "$2/nvidia/"* .
python3 -I /src/packages/prismos-settings/data/nvidia_channel.py prepare latest
"${apt[@]}" ./debs/*.deb "${headers[@]}"
if [[ ${PRISMOS_PACKAGES_CHANNEL:-stable} == beta ]]; then
    test ! -e "$2/prebuilt"
    install -m644 release/supported-gpus/supported-gpus.json "$2/supported-gpus.json"
    mv debs "$2/prebuilt"
fi
