#!/bin/bash
# Recreate the development image with the verified ISO and saved binary inputs.
# This path reuses compiled packages. Rebuild changed .debs before using it.
set -euo pipefail
cd "$(dirname "$0")/.."
# The old pinned base predates the current package and boot namespaces.
# Require an independently verified digest for the new base.
[[ ${PRISMOS_BASE_SHA256:-} =~ ^[[:xdigit:]]{64}$ ]] || {
    echo "Set PRISMOS_BASE_SHA256 to the verified SHA-256 of out/prismos-amd64.iso" >&2
    exit 1
}
printf '%s  out/prismos-amd64.iso\n' "$PRISMOS_BASE_SHA256" | sha256sum -c -
(cd out/prism-build && sha256sum -c SHA256SUMS)
if [[ ! -f out/dkms-3.5.1.tar.gz ]]; then
    docker run --rm -v "$PWD/build":/build:ro -v "$PWD/out":/out \
        prismos-builder bash /build/prism-dkms.sh /out --fetch
fi
if [[ ${PRISM_NEXT:-0} == 1 ]]; then
    grep -Eq '^[0-9a-f]{64}  prism-components\.tar$' out/prism-plasma68.deb.sha256
    grep -Eq '^[0-9a-f]{64}  ocean-sound-theme\.deb$' out/prism-plasma68.deb.sha256
    (cd out && sha256sum -c prism-plasma68.deb.sha256)
fi
docker run -e PRISM_NEXT="${PRISM_NEXT:-0}" --rm -i --network none --cap-add SYS_ADMIN --security-opt apparmor=unconfined \
    --cpus 10 --memory 6g -v "$PWD":/src:ro -v "$PWD/out":/out prismos-builder bash -es <<'BUILD'
mkdir /work
cd /work
xorriso -osirrox on -indev /out/prismos-amd64.iso -extract / /work/tree
unsquashfs -processors 8 -no-progress -d root tree/LiveOS/squashfs.img
grep -Fxq 'Package: prismos-base' root/var/lib/dpkg/status || {
    echo 'Base ISO predates the Prism OS namespace. Use a fresh source build.' >&2
    exit 1
}
python3 /src/tools/check-prism-namespace.py --image root tree/boot
cp -r /out/prism-build/{p,debs} .
python3 /src/tools/check-prism-namespace.py debs
if [[ $PRISM_NEXT == 1 ]]; then
    bash /src/build/prism-next/refresh.sh
    bash /src/tools/prism-attach-runtime.sh /work/debs </out/prism-components.tar
fi
bash /src/build/prism-stage.sh
if [[ $PRISM_NEXT == 1 ]]; then
    bash /src/build/prism-next/install.sh
    python3 /src/tools/check-apps.py --rootfs /work/root
    export PRISM_VERSION=1.0-refraction-rc6-dev
    export PRISM_DISPLAY_VERSION="1.0 — Refraction (RC6)"
fi
bash /src/build/prism-pack.sh
BUILD
