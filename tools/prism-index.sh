#!/bin/bash
# Run in the isolated Debian builder on a reviewed package pool.
set -euo pipefail
cd "${1:?archive directory}"
test -d pool/main
for suite in "${@:2}"; do
    [[ $suite == stable || $suite == beta ]]
    dist=dists/$suite
    dst=$dist/main/binary-amd64
    mkdir -p "$dst"
    apt-ftparchive packages pool/main > "$dst/Packages"
    # apt-ftparchive can report a read error yet return success.
    test "$(grep -c '^Package: ' "$dst/Packages")" -eq "$(find pool/main -type f -name '*.deb' | wc -l)"
    grep -q '^Package: prismos-base$' "$dst/Packages"
    gzip -9n < "$dst/Packages" > "$dst/Packages.gz"
    (
        cd "$dist"
        apt-ftparchive -o 'APT::FTPArchive::Release::Origin=Prism OS' \
            -o 'APT::FTPArchive::Release::Label=Prism OS' \
            -o "APT::FTPArchive::Release::Suite=$suite" \
            -o "APT::FTPArchive::Release::Codename=$suite" \
            -o APT::FTPArchive::Release::Architectures=amd64 \
            -o APT::FTPArchive::Release::Components=main \
            release . | sed "/^Date:/a Valid-Until: $(date -Ru -d '+30 days')" > Release.new
        grep -q '^Valid-Until:' Release.new
        mv Release.new Release
    )
done
