#!/usr/bin/env bash
# Experimental Plasma 6.8 profile. Only install into the staging tree.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
profile=$root/build/prism-next
work=${1:?Provide an empty Linux build directory}
mkdir -p "$work"
work=$(realpath "$work")
mkdir "$work"/{sources,packages,headers,build,stage}
cd "$work/sources"
while read -r hash archive; do
    module=${archive%.tar.xz}
    case "$module" in
        qt6-*) url=https://download.qt.io/official_releases/qt/6.12/6.12.1/submodules/qt${module#qt6-}-everywhere-src-6.12.1.tar.xz ;;
        kio) url=https://download.kde.org/stable/frameworks/6.33/kio-6.33.0.tar.xz ;;
        *) url=https://download.kde.org/stable/plasma/6.8.4/$module-6.8.4.tar.xz ;;
    esac
    if [[ -n ${ARCHIVE_DIR:-} ]]; then
        cp "$ARCHIVE_DIR/$archive" .
    else
        curl --retry 3 -fsSL "$url" -o "$archive"
    fi
    echo "$hash  $archive" | sha256sum -c -
    mkdir "$module"
    tar xf "$archive" -C "$module" --strip-components=1
    for patchfile in "$profile/$module/"*.patch; do
        [[ -f $patchfile ]] || continue
        patch -d "$module" -p1 --batch --forward --fuzz=0 <"$patchfile"
    done
done < "$profile/sources.sha256"
(cd kwin/src && cp --parents backends/libinput/device.h tabbox/{tabbox,tabboxconfig,tabboxhandler}.h "$work/headers/")
cd "$work/packages"
modules=(ui shell overlays desktop-view setup system-dialogs session launch settings files store taskmanager terminal welcome)
for module in branding "${modules[@]}"; do
    cp -a "$root/packages/prismos-$module" .
done
git apply --check "$profile/shell.patch"
git apply "$profile/shell.patch"
[[ ${PREPARE_ONLY:-0} == 1 ]] && exit 0
# These are SDK builds. The patched source trees need their own distro packages.
build() {
    local name=$1 src=$2
    shift 2
    cmake -S "$src" -B "$work/build/$name" -G Ninja -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF "$@"
    cmake --build "$work/build/$name" --parallel "${JOBS:-6}"
    DESTDIR="$work/stage" cmake --install "$work/build/$name"
}
build applets "$profile" -DSOURCES="$work/sources"
for module in "${modules[@]}"; do
    args=()
    if [[ $module == shell ]]; then
        args=(-DPRISM_KWIN_HEADERS="$work/headers" -DBUILD_TESTING=ON)
    fi
    build "$module" "prismos-$module" "${args[@]}"
done
# KWin hides some C++ methods that are declared in the installed headers.
# A linker can leave an unresolved call in a plugin until the first use.
while IFS= read -r -d '' plugin; do
    report=$(ldd -r "$plugin" 2>&1)
    if grep -Eq 'undefined symbol|not found' <<<"$report"; then
        echo "$report" >&2
        exit 1
    fi
done < <(find "$work/stage" -path '*/plugins/kwin/*.so' -print0)
QT_QPA_PLATFORM=offscreen ctest --test-dir "$work/build/shell" --output-on-failure --no-tests=error
# CMake excludes these assets normally installed by debhelper.
for module in branding shell; do
    (
        cd "prismos-$module"
        while read -r pattern dest; do
            case "$dest" in
                usr/share/plasma/*|usr/share/kwin/*|usr/share/aurorae/*|usr/share/applications/*|usr/share/color-schemes/*|usr/share/icons/*|usr/share/prismos/themes/*|etc/xdg/*|etc/skel/*)
                    mkdir -p "$work/stage/$dest"
                    # The manifest contains file globs.
                    cp -a $pattern "$work/stage/$dest"
                    ;;
            esac
        done < debian/install
    )
done
