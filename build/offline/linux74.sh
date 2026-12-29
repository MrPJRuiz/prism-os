#!/bin/bash
# Build in a clean, disposable Debian 13 builder. No machine keys are inputs.
set -euo pipefail
cc=x86_64-linux-gnu-gcc-16
test "$("$cc" -dumpfullversion)" = 16.2.0
kernel_make() { make CC="$cc" "$@"; }
fixes=$(realpath "$(dirname "$0")/linux74-patches")
base=$(realpath "$1")
archive=$(realpath "$2")
out=$(realpath "$3")
test ! -d linux-7.4
echo "59e4a4492710120c2bbbb4308a230137d40e5c3addfda656ef443153f02c5db6  $archive" | sha256sum -c -
# Debian's EFI lockdown policy, pinned to the reviewed downstream patches.
patches=$(realpath "$4")
echo "3fe5f9eefaa5128780ddde083ac0aef2f1c53aa3ab7885c77665fb7ee2430093  $patches" | sha256sum -c -
tar xf "$archive"
tar xf "$patches" debian/patches/features/all/lockdown
cd linux-7.4
for delta in ../debian/patches/features/all/lockdown/efi-*.patch; do
    patch -p1 --batch < "$delta"
done
for fix in i2c-rhpx x509-legacy-akid; do
    patch -p1 --batch --fuzz=0 < "$fixes/$fix.patch"
done
cp "$base" .config
scripts/config --set-str LOCALVERSION -prism-beta4 -d LOCALVERSION_AUTO \
    -e MODULE_SIG -e MODULE_SIG_ALL --set-str MODULE_SIG_KEY certs/signing_key.pem \
    --set-str SYSTEM_TRUSTED_KEYS '' --set-str SYSTEM_REVOCATION_KEYS '' \
    -d MODULE_COMPRESS_XZ -e MODULE_COMPRESS_ZSTD -e INTEGRITY_MACHINE_KEYRING \
    -e LOCK_DOWN_KERNEL_FORCE_NONE -e LOCK_DOWN_IN_EFI_SECURE_BOOT \
    -d DEBUG_INFO_DWARF_TOOLCHAIN_DEFAULT -e DEBUG_INFO_NONE
kernel_make olddefconfig
grep -qx 'CONFIG_GCC_VERSION=160200' .config
for option in EFI_STUB MODULE_SIG_ALL INTEGRITY_MACHINE_KEYRING LOCK_DOWN_IN_EFI_SECURE_BOOT \
              ACPI I2C X509_CERTIFICATE_PARSER INTEGRITY_PLATFORM_KEYRING; do
    grep -Fx "CONFIG_$option=y" .config
done
v=7.4.0-prism-beta4
test "$(kernel_make -s kernelrelease)" = "$v"
kernel_make -j"${JOBS:-12}" bzImage modules
pkg=$PWD/../linux-pkg
test ! -e "$pkg"
mkdir -p "$pkg"/{DEBIAN,usr/lib/prismos,boot,usr/src}
kernel_make -j8 modules_install INSTALL_MOD_PATH="$pkg/usr" INSTALL_MOD_STRIP=1
headers="$pkg/usr/src/linux-headers-$v"
kernel_make run-command KBUILD_RUN_COMMAND="scripts/package/install-extmod-build $headers"
install -Dm755 scripts/sign-file "$headers/scripts/sign-file"
ln -sfn "/usr/src/linux-headers-$v" "$pkg/usr/lib/modules/$v/build"
install -m644 arch/x86/boot/bzImage "$pkg/usr/lib/prismos/vmlinuz-$v"
install -m644 .config "$pkg/boot/config-$v"
install -m600 System.map "$pkg/boot/System.map-$v"
test -z "$(find "$pkg" -name '*.pem' -o -name '*.key')"
cat >"$pkg/DEBIAN/control" <<EOF
Package: prismos-linux74
Version: 7.4.0-4
Architecture: amd64
Maintainer: Prism OS Developers <updates@sysvoid.com>
Description: Prism Beta Linux 7.4 Final with matching module build headers
EOF
dpkg-deb --root-owner-group -Zzstd -z5 --build "$pkg" "$out/linux.deb"
