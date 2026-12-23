#!/bin/bash
# Pair the rebuilt arch-dependent components with their matching UI files.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
base=$(realpath "${1:?original native bundle}")
built=$(realpath "${2:?LibreOffice source tree}/instdir/share/config/soffice.cfg")
mkdir "${3:?new output directory}"
out=$(realpath "$3")
(cd "$base/updates"; grep '  libreoffice-uiconfig-' "$here/../lean.sha256" | sha256sum -c -)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
for module in calc draw impress writer; do
    pkg=libreoffice-uiconfig-$module
    dir=$work/$pkg
    dpkg-deb -R "$base/updates/${pkg}_"*.deb "$dir"
    (
        cd "$dir"
        cfg=usr/lib/libreoffice/share/config/soffice.cfg
        case "$module" in
            calc) changed=(scalc/statusbar/statusbar.xml) ;;
            writer) changed=(swriter/statusbar/statusbar.xml) ;;
            impress) changed=(simpress/statusbar/statusbar.xml simpress/ui/presentationdialog.ui) ;;
            draw) changed=() ;;
        esac
        for file in "${changed[@]}"; do
            test -s "$built/modules/$file"
            test -s "$cfg/modules/$file"
            if cmp -s "$built/modules/$file" "$cfg/modules/$file"; then
                echo "Missing Office customization in $file" >&2
                exit 1
            fi
        done
        while IFS= read -r -d '' file; do
            relative=${file#"$cfg/"}
            if [[ -f "$built/$relative" ]]; then
                cp "$built/$relative" "$file"
            fi
        done < <(find "$cfg" -type f -print0)
        find usr -type f -exec md5sum {} + >DEBIAN/md5sums
        grep -Fxq 'Version: 4:26.8.4.1-1' DEBIAN/control
        sed -i '/^Version:/s/$/+prismos1/' DEBIAN/control
        dpkg-deb --root-owner-group -b . "$out/"
    )
done
