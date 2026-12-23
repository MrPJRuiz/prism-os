#!/bin/bash
set -euo pipefail
cd /work
ulimit -c 0
if compgen -G "root/core.*" >/dev/null; then exit 1; fi
test -e /.dockerenv
mount -t proc -o ro proc root/proc
trap 'umount root/dev; umount root/proc' EXIT
mount --bind /dev root/dev
export DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8
for entry in usr/lib/{dri,gbm,pipewire-0.3,spa-0.2,prismos-session,kf6/kioworker} usr/share/xkeyboard-config-2; do
    if [[ -e root/$entry || -L root/$entry ]]; then
        echo "Unexpected path in base image: $entry" >&2
        exit 1
    fi
done
# A valid checksum can still identify a previous build of the private desktop.
expected=$(awk '/^Version: / {print $2; exit}' /src/build/prism-next/package.sh)
actual=$(dpkg-deb -f /out/prism-plasma68.deb Version)
if [[ -z $expected || $actual != "$expected" ]]; then
    echo "Expected Prism desktop $expected, found $actual. Rebuild the SDK package." >&2
    exit 1
fi
(cd /out/ssh-pool && sha256sum -c /src/build/prism-next/ssh.sha256)
mkdir -p root/usr/share/prism-ssh
while read -r hash file; do
    install -m644 "/out/ssh-pool/$file" root/usr/share/prism-ssh/
done < /src/build/prism-next/ssh.sha256
for component in bin/prismos-{settings,welcome,auto-theme} \
    share/plasma/wallpapers/org.kde.image/contents/ui/main.qml \
    lib/qt6/plugins/plasma/applets/org.kde.plasma.weather.so; do
    test -s "root/opt/prism68/$component" || {
        echo "Missing $component. Include the SDK payload in the component packages." >&2
        exit 1
    }
done
test "$(dpkg-deb -f /out/ocean-sound-theme.deb Package)" = ocean-sound-theme
test "$(dpkg-deb -f /out/ocean-sound-theme.deb Version)" = 6.8.4-1+prism1
cp /out/{prism-plasma68,ocean-sound-theme}.deb root/tmp/
chroot root dpkg -i /tmp/prism-plasma68.deb /tmp/ocean-sound-theme.deb
chroot root bash -es -- --image-build < /src/build/prism-next/retire-duplicate-apps.sh
for prefix in usr/lib/x86_64-linux-gnu opt/prism68/lib; do
    test -s "root/$prefix/qt6/plugins/plasma/kcms/systemsettings/kcm_krdpserver.so"
    # Resolve absolute plugin links inside the image, not against the builder.
    formats="/$prefix/qt6/plugins/imageformats"
    chroot root test -s "$formats/libqwebp.so"
    reader=kimg
    if [[ $prefix == opt/* ]]; then reader=prism; fi
    for format in heif avif jxl; do
        chroot root test -s "$formats/${reader}_$format.so"
    done
done
test -s root/opt/prism68/share/plasma/plasmoids/org.prismos.quicksettings/contents/ui/AddressBanner.qml
chroot root test -r /usr/lib/gbm/dri_gbm.so
[[ $(chroot root readlink /usr/lib/gbm/nvidia-drm_gbm.so) == /usr/lib/x86_64-linux-gnu/gbm/nvidia-drm_gbm.so ]]
chroot root test -x /usr/lib/kscreenlocker_worker
chroot root /opt/prism68/lib/ld-linux-x86-64.so.2 --list /usr/lib/kscreenlocker_worker | grep -F /usr/lib/x86_64-linux-gnu/libpam.so.0
chroot root permission-hardener enable
chroot root apt-get check
test -z "$(chroot root dpkg --audit)"
chroot root bash -eu -s < /src/build/hooks/88-image-manifest.sh
chroot root /opt/prism68/bin/kwin_wayland --version 2>&1 | grep 6.8.4
chroot root env QT_QPA_PLATFORM=offscreen /opt/prism68/bin/plasmashell --version 2>&1 | grep 6.8.4
chroot root /opt/prism68/bin/qtpaths6 --qt-version | grep 6.12.1
test -r root/opt/prism68/lib/libKF6CoreAddons.so.6.33.0
for exe in root/opt/prism68/bin/*; do
    [[ -x $exe ]] || continue
    # Exercise the interpreter declared in the executable, as the desktop does.
    resolved=$(chroot root env LD_TRACE_LOADED_OBJECTS=1 "${exe#root}")
    if ! grep -qF '/opt/prism68/lib/ld-linux-x86-64.so.2' <<<"$resolved"; then
        echo "Unexpected runtime loader for $exe" >&2
        exit 1
    fi
    if grep -E '=> (not found|/(usr/)?lib(64)?/)' <<<"$resolved"; then
        echo "Missing or host libraries found in $exe" >&2
        exit 1
    fi
done
