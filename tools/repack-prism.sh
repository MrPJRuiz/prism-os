#!/bin/bash
# Recreate the development image with the verified ISO and saved binary inputs.
# This path reuses compiled packages. Rebuild changed .debs before using it.
set -euo pipefail
cd "$(dirname "$0")/.."
echo '3a67fbb813b1ff82eb04f2479417db6938d18de6986af61223cc10ea80347d17  out/wildos-amd64.iso' | sha256sum -c -
(cd out/prism-build && sha256sum -c SHA256SUMS)
docker run --rm -i --network none --cap-add SYS_ADMIN --security-opt apparmor=unconfined \
    --cpus 10 --memory 6g -v "$PWD":/src:ro -v "$PWD/out":/out wildos-builder bash -es <<'BUILD'
mkdir /work
cd /work
xorriso -osirrox on -indev /out/wildos-amd64.iso -extract / /work/tree
unsquashfs -processors 8 -no-progress -d root tree/LiveOS/squashfs.img
cp -r /out/prism-build/{p,debs} .
bash /src/build/prism-stage.sh
bash /src/build/prism-pack.sh
BUILD