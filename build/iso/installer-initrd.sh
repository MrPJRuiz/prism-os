#!/bin/bash
# Stage the live-only service and Plymouth theme before generating initramfs.
set -euo pipefail
root=${1:?staging root}
art=${2:?loading screen}
here=$(dirname "$0")
dest=$root/usr/libexec/prismos-live
if [[ ${PRISM_BOOT_PROFILE:-} = beta ]]; then
    install -Dm755 "$here/beta/live-session" "$dest/install-session"
    install -Dm644 "$here/beta/prism-install.service" "$root/usr/lib/systemd/system/prism-install.service"
else
    install -Dm755 "$here/installer-display" "$dest/installer-display"
fi
gcc -Wall -Wextra -O2 -s "$here/installer-xbackground.c" -lX11 -o "$dest/xbackground"
magick "$art" -resize 1280x720! -depth 8 "BGRA:$root/usr/share/prismos-live/loading.bgra"
install -Dm755 "$here/../../tools/live-status.sh" "$dest/status"
# Generate a transient drop-in only for direct USB installs.
gen=$root/usr/lib/systemd/system-generators/prism-usb
if [[ ${PRISM_BOOT_PROFILE:-} = beta ]]; then
    install -Dm755 "$here/beta/prism-usb" "$gen"
else
cat >"$gen" <<'GEN'
#!/bin/sh
[ ! -e /etc/initrd-release ] || exit 0
case " $(cat /proc/cmdline) " in *" rd.live.image "*) ;; *) exit 0 ;; esac
case " $(cat /proc/cmdline) " in *" prismos.mode=install "*) ;; *) exit 0 ;; esac
mkdir -p "$1/sddm.service.d"
printf '%s\n' '[Service]' 'ExecStart=' 'ExecStart=/bin/sh /usr/libexec/prismos-live/installer-display' >"$1/sddm.service.d/installer.conf"
GEN
chmod 755 "$gen"
fi
theme=$root/usr/share/plymouth/themes/prism-live
mkdir -p "$theme"
install -m644 "$art" "$theme/loading.png"
cat >"$theme/prism-live.plymouth" <<'THEME'
[Plymouth Theme]
Name=Prism OS Live
ModuleName=script
[script]
ImageDir=/usr/share/plymouth/themes/prism-live
ScriptFile=/usr/share/plymouth/themes/prism-live/live.script
THEME
cat >"$theme/live.script" <<'SCRIPT'
w = Window.GetWidth();
h = Window.GetHeight();
background = Sprite(Image("loading.png").Scale(w, h));
bar = Sprite(Image("progress.png"));
bar.SetPosition(w * 0.073, h * 0.59, 1);
fun refresh () {
    global.t += 0.035;
    bar.SetX(w * (0.077 + 0.075 * (1 + Math.Sin(global.t))));
}
t = 0;
Plymouth.SetRefreshFunction(refresh);
SCRIPT
magick -size 75x5 xc:'#0864dc' "PNG32:$theme/progress.png"
