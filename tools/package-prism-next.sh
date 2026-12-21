#!/bin/bash
# Pass the name of the running SDK container and its stage path.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p out
docker exec -i "${1:?SDK container required}" bash -s -- "${2:-/work/stage}" <build/prism-next/runtime.sh |
    docker run --rm -i --network none -v "$PWD":/src:ro -v "$PWD/out":/out prismos-builder bash -ec '
        mkdir -p /work/pkg/opt/prism68
        tar -xf - -C /work/pkg/opt/prism68
        bash /src/build/prism-next/package.sh'
(cd out && sha256sum prism-plasma68.deb >prism-plasma68.deb.sha256)
