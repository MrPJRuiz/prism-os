#!/bin/bash
# Run in an isolated Debian image builder. Sign Release before sealing the root.
set -euo pipefail
: "${1:?staging directory}" "${2:?download cache}" "${3:?image kernel}"
base=/usr/share/prism-offline
dest=$1$base
cache=$2
test ! -e "$dest"
mkdir -p "$dest/repo"
install -m644 "$cache"/GE-Proton*.tar.gz "$dest/"
install -m644 "$cache/SteamLinuxRuntime_4.tar.xz" "$dest/"
if [[ ${PRISMOS_PACKAGES_CHANNEL:-stable} == beta ]]; then
    version=$(python3 -I /src/packages/prismos-settings/data/nvidia_channel.py version latest)
    while read -r hash file; do
        case "$file" in libxnvctrl0_*) continue ;; esac
        name=${file%%_*}
        arch=${file##*_}
        pkg="$cache/prebuilt/${name}_$version-0prism1_$arch"
        test "$(dpkg-deb -f "$pkg" Version)" = "$version-0prism1"
        install -m644 "$pkg" "$dest/repo/"
    done < /src/packages/prismos-settings/data/nvidia-templates.sha256
    install -m644 "$cache/supported-gpus.json" "$dest/"
else
    install -d "$dest/nvidia"
    install -m644 "$cache"/nvidia/{driver.run,open.tar.gz,*.deb} "$dest/nvidia/"
fi
echo "$3" >"$dest/kernel"
python3 -I /src/packages/prismos-settings/data/nvidia_channel.py version latest > "$dest/driver-version"
# A private list directory prevents a local refresh from flushing online sources.
cat > "$dest/apt.conf" <<EOF
Dir::Etc::sourcelist "$base/offline.list";
Dir::Etc::sourceparts "-";
Dir::State::lists "/var/lib/prism-offline/lists";
Acquire::Languages "none";
Acquire::Retries "0";
EOF
echo "deb [signed-by=/usr/share/keyrings/prism-archive.asc] file:$base/repo ./" > "$dest/offline.list"
cd "$dest/repo"
for file in "$cache"/debs/*.deb; do
    name=$(basename "$file")
    test ! -e "${name//%3a/_}"
    install -m644 "$file" "${name//%3a/_}"
done
test -e "linux-headers-$3"_*amd64.deb
apt-ftparchive packages . > Packages
apt-ftparchive -o APT::FTPArchive::Release::Label=PrismOffline release . > ../Release
mv ../Release .
