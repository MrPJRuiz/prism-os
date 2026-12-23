# Sourced for USB only. Keep menu labels rasterized for signed GRUB.
root=$(cd "$(dirname "$0")/../../.." && pwd)
bg='#f4f8ff'
magick "$root/packages/prismos-installer/files/calamares/branding/prismos/refraction-light.png" -resize 1600x900! PNG32:"$out/wallpaper.png"
rsvg-convert -w 70 -h 70 "$root/branding/logo/prism-os-icon-light.svg" -o "$work/logo.png"
light_text() { text "$@" | sed 's/#e8ecf8/#101d40/'; }
svg "$work/card.png" 480 576 "<rect x='1' y='1' width='478' height='574' rx='26' fill='$bg' stroke='white' stroke-width='2'/>
$(light_text 120 60 36 750 1 start 'Prism OS')$(light_text 121 87 19 450 .9 start Refraction)
<path d='M32 475H448M32 523H448' stroke='#cfdaed'/>"
magick "$work/card.png" "$work/logo.png" -geometry +32+24 -composite "PNG32:$out/card.png"
svg "$out/footer.png" 420 36 "$(light_text 4 23 15 550 1 start '↑ ↓    Choose         Enter    Select')"
svg "$out/back.png" 420 36 "$(light_text 4 23 15 550 1 start '↑ ↓    Choose         Enter    Select         Esc    Back')"
item() {
    local path desc="$4"
    case $1 in
        prismos-install*) path='M12 3v12m-5-5 5 5 5-5M3 14v6h18v-6';;
        prismos-try*) path='M4 5h16v12H4zM1 20h22';;
        prismos-check) path='M7 8h10v13H7zM9 8V3h6v5m-3 5v3'; desc='';;
        prismos-language-*) path='M2 12h20M12 2C6 8 6 16 12 22C18 16 18 8 12 2M2 12a10 10 0 1 0 20 0a10 10 0 1 0-20 0';;
        *) path='M3 6h18M3 12h18M3 18h18M7 4v4m9 2v4m-7 2v4';;
    esac
    local y=39
    if [ -n "$desc" ]; then y=29; fi
    svg "$out/icons/$1.png" 282 66 "<g fill='none' stroke='#10264d' stroke-width='1.7' stroke-linecap='round' stroke-linejoin='round'><path transform='translate(4 19) scale(1.15)' d='$path'/></g>$(light_text 52 "$y" 18 650 1 start "$3")$(light_text 52 49 13 450 1 start "$desc")"
}
# The same icon is used in both states. Keep dark text readable on selection.
for state in item select; do
    fill=$bg; edge=$bg
    if [ "$state" = select ]; then fill='#c6dfff'; edge='#0864dc'; fi
    svg "$work/row.png" 420 66 "<rect x='1' y='1' width='418' height='64' rx='13' fill='$fill' stroke='$edge' stroke-width='2'/><path d='M381 33h18m-7-7 7 7-7 7' stroke='#12305b' stroke-width='2' fill='none'/>"
    for crop in w:14x66+0+0 c:1x66+14+0 e:44x66+376+0; do
        magick "$work/row.png" -crop "${crop#*:}" +repage "PNG32:$out/${state}_${crop%:*}.png"
    done
done
# The last slice includes the arrow. Keep at least 80px for hidden titles.
# GRUB reserves at least 28 pixels. Only paint the middle six.
svg "$out/track_c.png" 1 28 "<rect y='11' width='1' height='6' fill='#ccdbf5'/>"
svg "$out/fill_c.png" 1 28 "<rect y='11' width='1' height='6' fill='#0864dc'/>"
for name in theme advanced-efi advanced-pc language; do
    hint=back
    if [ "$name" = theme ]; then hint=footer; fi
    {
        cat <<TXT
desktop-image: "wallpaper.png"
desktop-color: "$bg"
title-text: ""
terminal-left: "0"
terminal-top: "0"
terminal-width: "100%"
terminal-height: "100%"
terminal-border: "0"
+ boot_menu {
    left = 4%+30
    top = 50%-174
    width = 420
    height = 360
    item_height = 66
    item_spacing = 6
    item_padding = 0
    icon_width = 282
    icon_height = 66
    item_icon_space = 0
    item_color = "$bg"
    selected_item_color = "#c6dfff"
    item_pixmap_style = "item_*.png"
    selected_item_pixmap_style = "select_*.png"
    scrollbar = false
}
+ image {
    left = 4%+30
    top = 50%+193
    file = "$hint.png"
}
TXT
        if [ "$name" = theme ]; then
            cat <<TXT
+ label {
    id = "__timeout__"
    left = 4%+34
    top = 50%+241
    color = "#10264d"
    text = "Starting in %d seconds"
}
+ progress_bar {
    id = "__timeout__"
    left = 4%+34
    top = 50%+254
    width = 412
    height = 28
    bar_style = "track_*.png"
    highlight_style = "fill_*.png"
    text = ""
}
TXT
        fi
        cat <<TXT
+ image {
    left = 4%
    top = 50%-288
    file = "card.png"
}
TXT
    } >"$out/$name.txt"
done
svg "$work/loading.png" 480 210 "<rect width='480' height='210' rx='26' fill='$bg'/>$(light_text 128 83 40 750 1 start 'Prism OS')$(light_text 129 114 19 450 1 start Refraction)$(light_text 36 170 18 550 1 start 'Starting Prism OS…')"
magick "$out/wallpaper.png" "$work/loading.png" -geometry +80+345 -composite "$work/logo.png" -geometry +116+397 -composite "PNG32:$out/background.png"
