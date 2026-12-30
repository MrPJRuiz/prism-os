#!/bin/bash
# Build the Beta USB and installed boot surfaces from the desktop artwork.
set -euo pipefail
root=$(realpath "${1:?staged root}")
media=$(realpath "${2:?staged media}")
here=$(dirname "$(realpath "$0")")
grep -qx 'Suites: beta' "$root/etc/apt/sources.list.d/prismos.sources"
brand=/src/packages/prismos-branding/files
share=$root/usr/share
wall=$share/wallpapers/PrismIdle
usb=$media/boot/grub/themes/prismos
grub=$root/boot/grub/themes/prismos
installer=$root/etc/calamares/branding/prismos
ply=$share/plymouth/themes
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
logo=$brand/still-light/start.svg
render() {
    rsvg-convert -w "$1" -h "$1" "$logo" -o "$2"
}
for pair in light-mark:120 mark:160 mark-large:400 logo:256; do
    render "${pair#*:}" "$installer/${pair%:*}.png"
done
render 148 "$share/prismos/lock-ui/mark.png"
render 70 "$tmp/mark.png"
install -m644 "$brand"/look-and-feel/contents/lockscreen/{LockScreen,MainBlock}.qml "$share/plasma/look-and-feel/org.prismos.desktop/contents/lockscreen/"
install -m644 "$brand"/lock-ui/{AccountDock,LockClock}.qml "$share/prismos/lock-ui/"
install -m644 "$brand/sddm/prismos/Main.qml" "$share/sddm/themes/prismos/"
install -m644 "$brand/xdg/prismosrc" "$root/etc/xdg/"
install -m644 "$brand/skel/.config/prismosrc" "$root/etc/skel/.config/"
# Firmware has no reliable local zone. Hold dawn through USB setup and
# use the night scene behind the installed boot selector and disk prompts.
convert "$wall/dawn-4K.png" -resize 1600x900! PNG32:"$usb/wallpaper.png"
convert "$wall/day-4K.png" -resize 2560x1440! PNG24:"$installer/refraction-light.png"
install -m644 "$installer/refraction-light.png" "$share/wallpapers/PrismCity/setup.png"
convert "$wall/night-4K.png" -resize 1920x1080! PNG24:"$grub/background.png"
for image in "$share/prismos-startup/selector.png" "$ply/prismos/v5/sky.png" "$ply/prismos/v5/handoff.png" "$ply/prismos/greeting.png"; do
    install -m644 "$grub/background.png" "$image"
done
if ! grep -q '^desktop-image:' "$grub/theme.txt"; then
    sed -i '/^desktop-color:/a desktop-image: "background.png"' "$grub/theme.txt"
fi
# Keep GRUB's signed loader, localized entry icons and hit geometry intact.
cat >"$tmp/card.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="480" height="576">
 <rect x="1" y="1" width="478" height="574" rx="30" fill="#f4f8ff" stroke="#fff" stroke-width="2"/>
 <g fill="#151629" font-family="sans-serif"><text x="120" y="65" font-size="36">Prism OS</text>
 <text x="122" y="90" font-size="17" fill="#505779">Still Light</text></g>
 <path d="M32 475H448M32 523H448" stroke="#cfdaed"/>
</svg>
SVG
rsvg-convert "$tmp/card.svg" -o "$tmp/card.png"
convert "$tmp/card.png" "$tmp/mark.png" -geometry +32+24 -composite PNG32:"$usb/card.png"
cat >"$tmp/title.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="1600" height="900">
 <g fill="#16172b" font-family="sans-serif">
  <text x="214" y="463" font-size="56">Prism OS</text>
  <text x="126" y="521" font-size="22">Starting Prism OS…</text>
 </g>
</svg>
SVG
rsvg-convert "$tmp/title.svg" -o "$tmp/title.png"
convert "$usb/wallpaper.png" "$tmp/title.png" -composite "$tmp/mark.png" -geometry +122+403 -composite PNG32:"$usb/background.png"
install -m644 "$usb/background.png" "$ply/prism-live/loading.png"
convert "$usb/background.png" -resize 1280x720! -depth 8 "BGRA:$share/prismos-live/loading.bgra"
test "$(stat -c %s "$share/prismos-live/loading.bgra")" = 3686400
# Match the signed USB's existing early microcode and native kernel.
python3 "$here/still-light-initrd.py" "$media/live/initrd.img" "$root" usr/share/plymouth/themes/prism-live/loading.png
python3 "$here/still-light-initrd.py" "$root/boot/initrd.img-7.4-amd64" "$root" \
    usr/share/plymouth/themes/prismos/{greeting.png,v5/sky.png,v5/handoff.png} usr/share/prismos-startup/selector.png
