#!/bin/bash
# Run in the RC6 native SDK. Supply Debian archives fetched using signed
# APT indexes. Output goes into a fresh directory for PRISM_LOGIN_BIN.
set -euo pipefail
inputs=$(realpath "${1:?directory containing the four input files}")
dest=$(realpath -m "${2:?new output directory}")
src=$(realpath "$(dirname "$0")/../../..")
cd "$inputs"
sha256sum -c - <<'END'
78834aedf1f9f251a54be488429d7929cf6b6a825240f19b7473c7ad785b0ee5  kwin-dev.deb
e0dde1a0eab2409b7f7c63da2ba464aa6ce791367447f5f14a9faf2100d7b614  libkwin6.deb
54566e3902dcaab235fb096cf61c3736d46572994a6027762e14d37a9d0ebc99  broadcom-sta-dkms.deb
3e2038802b7317ffdd11d43282e92447dd8586bb564561b95e3273879d27f918  plasma-workspace.tar.xz
END
mkdir "$dest"
cp broadcom-sta-dkms.deb "$dest/"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
dpkg-deb -x "$inputs/kwin-dev.deb" kw
dpkg-deb -x "$inputs/libkwin6.deb" kw
cp -r "$src/packages/prismos-shell/lidtouchpad" .
(
flags="-I$PWD/kw/usr/include/kwin -I$PWD/kw/usr/include $(printf -- '-I%s ' /usr/include/KF6/*/) $(pkg-config --cflags Qt6Quick Qt6DBus Qt6Widgets)";cd lidtouchpad
moc=/usr/lib/qt6/libexec/moc; $moc $flags main.cpp -o main.moc;$moc $flags lidtouchpad.h -o moc.cpp
g++ -std=c++20 -O2 -fPIC -shared $flags *.cpp -o "$dest"/prismos_lidtouchpad.so -L../kw/usr/lib/x86_64-linux-gnu -l:libkwin.so.6 $(pkg-config --libs Qt6Quick Qt6DBus Qt6Widgets) -Wl,-z,defs -s
)
tar xf "$inputs/plasma-workspace.tar.xz" --wildcards '*/libkworkspace/*.h' '*/ksmserver/*.xml' '*/startkde/plasma-shutdown/*'
cd plasma-workspace-6.8.4
patch -p1 < "$src/build/prism-next/native/shutdown68.patch"
cat >CMakeLists.txt <<'END'
cmake_minimum_required(VERSION 3.22)
project(Shutdown LANGUAGES CXX)
set(CMAKE_INCLUDE_CURRENT_DIR ON)
set(QT_DEFAULT_MAJOR_VERSION 6)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_AUTOMOC ON)
find_package(ECM REQUIRED NO_MODULE)
list(APPEND CMAKE_MODULE_PATH ${ECM_MODULE_PATH} ${ECM_KDE_MODULE_DIR})
include(ECMQtDeclareLoggingCategory)

find_package(Qt6 REQUIRED COMPONENTS Core DBus Qml)
find_package(KF6Config REQUIRED)
find_package(KF6DBusAddons REQUIRED)
add_library(PW::KWorkspace INTERFACE IMPORTED)
target_link_libraries(PW::KWorkspace INTERFACE Qt6::Qml)
include_directories(libkworkspace)
add_subdirectory(startkde/plasma-shutdown)
END
echo '#define KWORKSPACE_EXPORT' >libkworkspace/kworkspace_export.h
sed -i 's/Qt::/Qt6::/g;/^kdbusaddons_generate/d;/^install(/d' startkde/plasma-shutdown/CMakeLists.txt
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBEXECDIR=lib/x86_64-linux-gnu/libexec
cmake --build build -j4
strip -o "$dest/plasma-shutdown" build/startkde/plasma-shutdown/plasma-shutdown
cd "$tmp"
for package in setup system-dialogs store settings; do
    target=prismos-$package
    case $package in
        setup) target=prismos-setup-wallet ;;
        system-dialogs) target=prismos-dialogs ;;
    esac
    cmake -S "$src/packages/prismos-$package" -B "b-$package" -DCMAKE_INSTALL_PREFIX=/usr \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_FLAGS_RELEASE="-O1 -DNDEBUG" -DCMAKE_INSTALL_SYSCONFDIR=/etc
    cmake --build "b-$package" -j6 --target "$target"
    strip -o "$dest/$target" "b-$package/$target"
done
