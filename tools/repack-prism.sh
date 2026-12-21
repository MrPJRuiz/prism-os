#!/bin/bash
# Recreate the development image with the verified ISO and saved binary inputs.
# This path reuses compiled packages. Rebuild changed .debs before using it.
set -euo pipefail
cd "$(dirname "$0")/.."
echo '3a67fbb813b1ff82eb04f2479417db6938d18de6986af61223cc10ea80347d17  out/wildos-amd64.iso' | sha256sum -c -
(cd out/prism-build && sha256sum -c SHA256SUMS)
if [[ ! -f out/dkms-3.5.1.tar.gz ]]; then
    docker run --rm -v "$PWD/build":/build:ro -v "$PWD/out":/out \
        wildos-builder bash /build/prism-dkms.sh /out --fetch
fi
if [[ ${PRISM_NEXT:-0} == 1 ]]; then
    (cd out && sha256sum -c prism-plasma68.deb.sha256)
fi
docker run -e PRISM_NEXT="${PRISM_NEXT:-0}" --rm -i --network none --cap-add SYS_ADMIN --security-opt apparmor=unconfined \
    --cpus 10 --memory 6g -v "$PWD":/src:ro -v "$PWD/out":/out wildos-builder bash -es <<'BUILD'
mkdir /work
cd /work
xorriso -osirrox on -indev /out/wildos-amd64.iso -extract / /work/tree
unsquashfs -processors 8 -no-progress -d root tree/LiveOS/squashfs.img
cp -r /out/prism-build/{p,debs} .
if [[ $PRISM_NEXT == 1 ]]; then bash /src/build/prism-next/refresh.sh; fi
bash /src/build/prism-stage.sh
if [[ $PRISM_NEXT == 1 ]]; then
    bash /src/build/prism-next/install.sh
    python3 /src/tools/check-apps.py --rootfs /work/root
    export PRISM_VERSION=1.0-refraction-rc5.1-dev
    export PRISM_DISPLAY_VERSION="1.0 — Refraction (RC5.1)"
fi
bash /src/build/prism-pack.sh
BUILD
