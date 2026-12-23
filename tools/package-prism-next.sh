#!/bin/bash
# Pass the name of the running SDK container and its stage path.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p out
stage=${2:-/work/stage}
work=$(dirname "$stage")
components=$(mktemp out/.prism-components.XXXXXXXX)
trap 'rm -f "$components"' EXIT
docker exec -i -e PRISM_SDK_PROJECTS="$work/packages" -e PRISM_SDK_BUILDS="$work/build" \
    "${1:?SDK container required}" bash -s -- prismos-shell prismos-settings prismos-welcome \
    <tools/prism-sdk-update.sh >"$components"
docker exec -i "${1:?SDK container required}" bash -s -- "${2:-/work/stage}" <build/prism-next/runtime.sh |
    docker run --rm -i --network none -v "$PWD":/src:ro -v "$PWD/out":/out prismos-builder bash -ec '
        mkdir -p /work/pkg/opt/prism68
        tar -xf - -C /work/pkg/opt/prism68
        bash /src/build/prism-next/package.sh'
mv "$components" out/prism-components.tar
(cd out && sha256sum prism-plasma68.deb ocean-sound-theme.deb prism-components.tar >prism-plasma68.deb.sha256)
