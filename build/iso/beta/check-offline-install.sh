#!/bin/bash
# Exercise the target's actual APT resolver before compressing the live root.
set -euo pipefail
root=${1:?staging root}
test -x "$root/usr/bin/unshare"
if grep -qx 'Suites: beta' "$root/etc/apt/sources.list.d/prismos.sources"; then
    read -r abi digest <"$root/usr/share/prism-beta-graphics/debian-kernel"
    test "$abi" = 7.4-amd64
    echo "$digest  $root/boot/vmlinuz-$abi" | sha256sum -c -
    test ! -e "$root/usr/share/prism-beta-graphics/linux.deb"
    test -f "$root/etc/prismos/single-boot"
    module_image="$root/usr/lib/modules/$abi/vmlinuz"
    cmp "$root/boot/vmlinuz-$abi" "$module_image"
    if [[ "$root/boot/vmlinuz-$abi" -ef "$module_image" ]]; then
        echo 'Separate the kernel files before extracting across filesystems' >&2
        exit 1
    fi
else
    test -s "$root/usr/share/prism-beta-graphics/linux.deb"
fi
test -s "$root/usr/share/prism-offline/repo/InRelease"
unshare --net -- chroot "$root" /bin/bash -se <<'CHECK'
set -euo pipefail
export LC_ALL=C
base=/usr/share/prism-offline
export APT_CONFIG=$base/apt.conf
version=$(cat "$base/driver-version")
k=$(cat "$base/kernel")
test -s "/boot/vmlinuz-$k"
test -x "/lib/modules/$k/build/scripts/sign-file"
test "$(x86_64-linux-gnu-gcc-16 -dumpfullversion)" = 16.2.0
test -s "$base/repo/linux-headers-${k}_"*"_amd64.deb"
dir=$(mktemp -d)
trap 'rm -rf -- "$dir"' EXIT
chmod 755 "$dir"
apt=(apt-get -o Dir::State::lists="$dir/lists" -o Dir::Cache::pkgcache= -o Dir::Cache::srcpkgcache=)
mkdir -p "$dir/lists/partial"
"${apt[@]}" --error-on=any update
"${apt[@]}" -y --print-uris --no-install-recommends --no-remove install \
    nvidia-open libnvidia-allocator1 libnvidia-egl-gbm1 nvidia-vulkan-icd \
    libgles-nvidia1 libgles-nvidia2 libnvidia-cfg1 libnvidia-encode1 \
    nvidia-driver-libs:i386 "nvidia-driver=$version-0prism1" \
    "nvidia-kernel-open-dkms=$version-0prism1" >"$dir/plan"
grep -q "^'file:.*nvidia-kernel-open-dkms_" "$dir/plan"
while read -r uri rest; do
    case "$uri" in
        "'file:$base/repo/"*) ;;
        "'"*) echo "Unexpected installer source $uri" >&2; exit 1 ;;
    esac
done <"$dir/plan"
CHECK
