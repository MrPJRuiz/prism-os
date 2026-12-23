#!/bin/bash
# Use authenticated Debian indexes for sid and trixie in the disposable builder.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
mkdir "${1:?new source directory}"
cd "$1"
apt-get source --download-only calamares=3.4.3-3 evolution-data-server=3.56.2-0+deb13u1 \
    sddm=0.21.0+git20260819.da0b64d-1 libreoffice=4:26.8.4.1-1 mesa=26.3.3-1 freerdp3=3.34.1+dfsg-2
curl -fL --retry 3 -o freerdp-3.35.0.tar.gz https://github.com/FreeRDP/FreeRDP/releases/download/3.35.0/freerdp-3.35.0.tar.gz
curl -fL --retry 3 -o spirv.tar.gz https://codeload.github.com/KhronosGroup/SPIRV-LLVM-Translator/tar.gz/refs/tags/v23.1.4
curl -fL --retry 3 -o headers.tar.gz https://codeload.github.com/KhronosGroup/SPIRV-Headers/tar.gz/5c6004e758e0c80185ef2cee93ae5c10fa342a5b
sha256sum --quiet -c "$here/sources.sha256"
