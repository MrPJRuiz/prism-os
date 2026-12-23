#!/bin/bash
# Read-only checks in the refreshed Beta VM or mounted trial root.
set -euo pipefail
export LC_ALL=C
grep -Fxq 'Suites: beta' /etc/apt/sources.list.d/prismos.sources
test ! -e /opt/prism68
test -z "$(dpkg --audit)"
for arch in i386 x86_64; do
    lib=/usr/lib/$arch-linux-gnu
    for file in "$lib"/{libgallium-*.so,libvulkan_*.so,libEGL_mesa.so.0,libGLX_mesa.so.0}; do
        deps=$(ldd -r "$file" 2>&1)
        if grep -E 'not found|undefined symbol|libLLVM[-.]19' <<<"$deps"; then
            echo "Broken graphics linkage in $file" >&2
            exit 1
        fi
        case "$file" in
            */libgallium-*|*/libvulkan_lvp.so) grep -Fq 'libLLVM.so.23.1' <<<"$deps" ;;
        esac
    done
done
for file in /usr/lib/x86_64-linux-gnu/{libfreerdp*.so.3,libwinpr*.so.3,spa-0.2/bluez5/libspa-bluez5.so,libpipewire-0.3.so.0}; do
    deps=$(ldd -r "$file" 2>&1)
    if grep -E 'not found|undefined symbol' <<<"$deps"; then
        echo "Broken media linkage in $file" >&2
        exit 1
    fi
done
for module in keyboard keyboardq; do
    grep -aFq 'Could not apply keyboard layout to the live desktop' \
        /usr/lib/x86_64-linux-gnu/calamares/modules/"$module"/libcalamares_viewmodule_"$module".so
done
for firmware in rtw88/rtw8822c{,_wow}_fw.bin rtl_bt/rtl8822cu_{config,fw}.bin; do
    test -s "/usr/lib/firmware/$firmware"
done
echo 'PASS graphics, audio, Bluetooth, FreeRDP, installer modules and Realtek firmware'
