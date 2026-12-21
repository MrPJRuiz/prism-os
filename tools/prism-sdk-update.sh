#!/bin/bash
# Run inside the pinned Arch SDK. stdout is a tar stream to the Debian builder.
set -euo pipefail
test "$(pacman -Q plasma-workspace)" = "plasma-workspace 6.8.4-1"
tmp=$(mktemp -d)
chmod 0711 "$tmp" # pacman's sandboxed downloader traverses to its own folder
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
for name in "$@"; do
    dest="$tmp/$name/opt/prism68"
    case $name in
        wildos-settings|wildos-welcome)
            project=${name#wildos-}
            build=/b/$project
            grep -Fxq "CMAKE_HOME_DIRECTORY:INTERNAL=/src/packages/$name" "$build/CMakeCache.txt"
            cmake --build "$build" -j6 >&2
            bins=("$name")
            if [[ $name == wildos-settings ]]; then bins+=(wildos-auto-theme); fi
            for bin in "${bins[@]}"; do
                install -Dm755 "$build/$bin" "$dest/bin/$bin"
                patchelf --set-interpreter /opt/prism68/lib/ld-linux-x86-64.so.2 --force-rpath \
                    --set-rpath /opt/prism68/lib:/opt/prism68/lib/wildos "$dest/bin/$bin"
            done
            ;;
        wildos-shell)
            # Plasma 6.8 embeds the applet QML and the configuration in its plugin.
            pkg=kdeplasma-addons-6.8.4-1-x86_64.pkg.tar.zst
            pacman -Swdd --noconfirm --cachedir "$tmp" kdeplasma-addons >&2
            echo "ea315eae747259169083132120d055f51b5fa587d016f07af49fc91ab2b2e845  $pkg" | sha256sum -c - >&2
            mkdir -p "$dest"
            bsdtar -xf "$pkg" -C "$dest" --strip-components 1 \
                'usr/lib/libplasmaweather*.so*' usr/lib/qt6/plugins/plasma/applets/org.kde.plasma.weather.so \
                usr/lib/qt6/plugins/plasma/weather_ions usr/share/plasma/weather \
                usr/share/plasma/desktoptheme/default/weather 'usr/share/locale/*/LC_MESSAGES/plasma_applet_org.kde.plasma.weather.mo'
            find "$dest/lib" -type f -name '*.so*' -exec patchelf --force-rpath --set-rpath /opt/prism68/lib {} \;
            install -Dm644 /src/packages/wildos-shell/wallpaper/plasma-image/main.qml \
                "$dest/share/plasma/wallpapers/org.kde.image/contents/ui/main.qml"
            ;;
    esac
done
tar -cf - .
