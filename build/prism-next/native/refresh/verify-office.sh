#!/bin/bash
# Verify each downstream patch against the actual sources without editing them.
set -euo pipefail
export LC_ALL=C
repo=$(realpath "$(dirname "$0")/../../../..")
patches=("$repo"/build/patches/libreoffice/*.patch)
test "${#patches[@]}" -eq 21
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "${1:?patched LibreOffice tree}"
awk '/^\+\+\+ b\// {print substr($2,3)}' "${patches[@]}" | sort -u >"$tmp/files"
tar cf - -T "$tmp/files" | tar -C "$tmp" -xf -
cd "$tmp"
picker=vcl/qt5/QtFilePicker.cxx
grep -Fq 'dynamic_cast<QDesktopUnixServices*>' "$picker"
sed -i 's/qdesktopunixservices_p.h/qgenericunixservices_p.h/;s/QDesktopUnixServices/QGenericUnixServices/' "$picker"
for ((i=${#patches[@]}-1;i>=0;i--)); do
    patch --silent --force --reverse --fuzz=0 -p1 <"${patches[i]}"
    echo "PASS ${patches[i]##*/}"
done
