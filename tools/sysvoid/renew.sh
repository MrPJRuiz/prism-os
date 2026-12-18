#!/bin/bash
# Refresh only previously approved, signed metadata. No signing of new package lists.
set -euo pipefail
cd "$(dirname "$0")/../.."
source tools/sysvoid/signing.sh
control="$HOME/.local/share/sysvoid-release"
cd "$control"
test -f approved.sha256
sha256sum --check --quiet approved.sha256
for channel in stable beta; do
    d="dists/$channel"
    if [[ -e "$d/InRelease" ]]; then
        gpg --batch --verify "$d/InRelease"
        expiry=$(date -d "$(sed -n 's/^Valid-Until: //p' "$d/InRelease")" +%s)
        if (( expiry > $(date -d +14days +%s) )); then continue; fi
    fi
    mkdir -p "$d"
    sed -e "s/^Date:.*/Date: $(date -Ru)/" -e "s/^Valid-Until:.*/Valid-Until: $(date -Ru -d +30days)/" \
        "approved/$channel/Release" > "$d/Release"
    sign --yes --detach-sign -o "$d/Release.gpg" "$d/Release"
    sign --yes --clearsign -o "$d/InRelease.new" "$d/Release"
    gpg --batch --verify "$d/InRelease.new"
    mv "$d/InRelease.new" "$d/InRelease"
done
