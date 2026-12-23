#!/bin/bash
# Read-only checks in the refreshed Beta VM, trial root or installed Beta PC.
set -euo pipefail
export LC_ALL=C
case ${1:-} in
    ''|--installed) ;;
    *) echo 'Usage: runtime-check.sh [--installed]' >&2; exit 2 ;;
esac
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
if [[ ${1:-} == --installed ]]; then
    test ! -e /usr/libexec/prismos-live/live-session
    kwin=$(dpkg-query -W -f='${Version}' kwin-wayland)
    candidate=$(apt-cache policy kwin-wayland | awk '/Candidate:/ {print $2}')
    if [[ $kwin != "$candidate" ]]; then
        echo "Check prismos-kwin.pref: installed KWin $kwin, APT candidate $candidate" >&2
        exit 1
    fi
    python3 - <<'PY'
import importlib
import subprocess
import sys

assert sys.version_info[:2] == (3, 14)
for module in ('apt', 'dbus', 'gi', 'numpy', 'yaml'):
    importlib.import_module(module)
for module in ('crcmod', 'hid', 'smbus'):
    query = subprocess.run(['dpkg-query', '-W', '-f=${db:Status-Status}', 'python3-' + module],
                           capture_output=True, text=True)
    if query.stdout == 'installed':
        importlib.import_module(module)
        print('PASS python3-' + module)
PY
    if dpkg-query -W -f='${db:Status-Status}' libgpg-error0:i386 2>/dev/null | grep -qx installed; then
        test "$(dpkg-query -W -f='${Version}' libgpg-error0:i386)" = \
             "$(dpkg-query -W -f='${Version}' libgpg-error0:amd64)"
    fi
else
    for module in keyboard keyboardq; do
        grep -aFq 'Could not apply keyboard layout to the live desktop' \
            /usr/lib/x86_64-linux-gnu/calamares/modules/"$module"/libcalamares_viewmodule_"$module".so
    done
    echo 'PASS installer keyboard modules'
fi
for firmware in rtw88/rtw8822c{,_wow}_fw.bin rtl_bt/rtl8822cu_{config,fw}.bin; do
    test -s "/usr/lib/firmware/$firmware"
done
echo 'PASS graphics, audio, Bluetooth and FreeRDP linkage and Realtek firmware files'
