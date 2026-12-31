#!/bin/bash
set -euo pipefail
k=7.4-amd64
test -x root/usr/bin/unshare
binary=dl/linux-binary-7.4-amd64_7.4-1~exp1_amd64.deb
test "$(dpkg-deb -f "$binary" Source)" = 'linux-signed-amd64 (7.4+1~exp1)'
dpkg-deb --fsys-tarfile "$binary" | tar -xOf - "./usr/lib/modules/$k/vmlinuz" | cmp - "root/boot/vmlinuz-$k"
mkdir -p media/{boot/grub,live,LiveOS,pool/{bios,efi}}
cp pool/shim*.deb media/pool/efi/
cp root/boot/vmlinuz-$k media/live/vmlinuz
cp -a /prism/. root/
lib=usr/lib/x86_64-linux-gnu
cp -a /install/usr/bin/calamares root/usr/bin/
cp -a /install/$lib/libcalamares*.so* root/$lib/
cp -a /install/$lib/calamares/modules/. root/$lib/calamares/modules/
p=/src/packages/prismos-installer/files
cp -r "$p/calamares/branding/prismos/." root/etc/calamares/branding/prismos/
cp "$p/calamares/modules/"*.conf root/etc/calamares/modules/
cp "$p/calamares/settings.conf" root/etc/calamares/
here=/src/build/iso/beta
bash "$here/stage-grub.sh"
bash "$here/stage-kernel.sh" root
install -m755 "$p"/libexec/{finalize-target,graphics,check-computer,install-bootloader-packages} "$here/target-boot" root/usr/libexec/prismos-installer/
install -m644 "$here/91-prism-target.conf" root/etc/dracut.conf.d/
# Keep the desktop and live boot environments separate.
install -m755 welcome/prismos-welcome root/usr/bin/
install -m755 setup/prismos-setup-helper root/usr/libexec/prismos/
strip root/usr/bin/prismos-welcome root/usr/libexec/prismos/prismos-setup-helper
cmake -S /src/packages/prismos-startup -B selector -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
cmake --build selector -j8
DESTDIR="$PWD/root" cmake --install selector --strip
install -m644 /src/packages/prismos-branding/files/plymouth/prismos/prismos.script root/usr/share/plymouth/themes/prismos/
install -m755 /src/packages/prismos-startup/files/dracut/90prismos-startup/module-setup.sh root/usr/lib/dracut/modules.d/90prismos-startup/
install -m644 /src/packages/prismos-startup/files/dracut/90prismos-startup/*.service root/usr/lib/dracut/modules.d/90prismos-startup/
# Show delayed jobs and errors, preserving the normal quiet graphical boot.
cat >root/etc/default/grub.d/99zz-prism-progress.cfg <<'CFG'
GRUB_CMDLINE_LINUX_DEFAULT="$GRUB_CMDLINE_LINUX_DEFAULT systemd.show_status=auto rd.systemd.show_status=auto"
CFG
install -m755 "$p/install-prismos" root/usr/bin/
install -Dm755 "${PRISM_MOK_CLIENT:-extra/mokutil-shim}" root/usr/libexec/prismos/mokutil-shim
install -Dm755 /src/packages/prismos-base/files/libexec/prism-enroll root/usr/sbin/prism-enroll
chroot root /usr/libexec/prismos/mokutil-shim --version
install -m755 "$p/libexec/finalize-target" root/usr/libexec/prismos-installer/
cp /src/packages/prismos-base/files/grub/10_prismos root/usr/lib/prismos/grub.d/
cp /src/packages/prismos-branding/files/dracut/42* root/etc/dracut.conf.d/
cp /src/packages/prismos-branding/files/dracut-modules/99prismos-boot-optional/module-setup.sh root/usr/lib/dracut/modules.d/99prismos-boot-optional/
# The cache may be supplied separately when upgrading an earlier RC6 base.
# Check it before moving the old payload out of the image.
offline=root/usr/share/prism-offline
if [[ -d extra/usr/share/prism-offline ]]; then
    source_cache=extra/usr/share/prism-offline
    test "$(cat "$source_cache/kernel")" = "$k"
    bash /src/build/offline/check-prebuilt.sh "$source_cache" root/usr/share/keyrings/prism-archive.asc
    test ! -e previous-offline
    mv "$offline" previous-offline
    mkdir -p "$offline"
    cp -a "$source_cache"/{apt.conf,offline.list,kernel,driver-version,supported-gpus.json,repo} "$offline/"
fi
test "$(cat "$offline/kernel")" = "$k"
bash /src/build/offline/check-prebuilt.sh "$offline" root/usr/share/keyrings/prism-archive.asc
bash "$here/stage-taskbar.sh" root
# Keep these already compressed archives outside squashfs for FAT32 USBs.
pin=root/usr/share/prismos-proton/pinned.json
install -Dm644 /src/packages/prismos-proton/data/pinned.json "$pin"
install -Dm755 /src/packages/prismos-proton/data/prism-gaming-progress root/usr/libexec/prismos/prism-gaming-progress
install -m755 "$here/stage-proton" root/usr/libexec/prismos-installer/
python3 -I "$here/stage-proton" "$pin" "${PRISM_GAMING_CACHE:-extra/usr/share/prism-offline}" media/pool/gaming
install -m755 /src/packages/prismos-settings/data/{settings-graphics-driver,nvidia_channel.py} root/usr/libexec/prismos/
chroot root apt-mark manual linux-headers-amd64 linux-image-amd64 linux-modules-amd64 dracut dracut-core plymouth plymouth-label
chroot root apt-get check
chroot root sbverify --list /boot/vmlinuz-$k |grep 'Debian Secure Boot Signer'
for bin in /usr/bin/calamares /usr/libexec/prismos/prismos-setup-helper /$lib/calamares/modules/partition/libcalamares_viewmodule_partition.so; do
 chroot root ldd "$bin" |grep 'not found' && exit 1 || :
done
bash /src/packages/prismos-branding/tools/grub-theme.sh usb "$PWD/media/boot/grub/themes/prismos" /src/branding/logo/prism-os-icon-light.svg Refraction /src/packages/prismos-live/files/languages
LANGUAGES="/src/packages/prismos-live/files/languages"
# One entry per language: picking it shows the main menu again with that
# language passed to the live system.
grep -v '^#' "$LANGUAGES" | awk -F '\t' '{
    printf "    menuentry \"%s\" --class prismos-lang-%s {\n        set prismos_lang=%s\n        export prismos_lang\n        configfile /boot/grub/grub.cfg\n    }\n", $3, $1, $1
}' > "grub-languages.cfg"
sed 's/@VOLID@/PRISMOS/g; /^@LANGUAGES@$/ {
r grub-languages.cfg
d
}' /src/build/iso/grub.cfg >media/boot/grub/grub.cfg
grub-script-check media/boot/grub/grub.cfg
PRISM_BOOT_PROFILE=beta bash /src/build/iso/installer-initrd.sh root media/boot/grub/themes/prismos/background.png

mv root/etc/dracut.conf.d/91-prism-target.conf root/run/
cp /src/build/hooks/80-live-initrd.sh root/run/live.sh
chroot root bash -e /run/live.sh

mv root/run/91-prism-target.conf root/etc/dracut.conf.d/
mv root/live-initrd.img media/live/initrd.img
chroot root dracut -f --no-hostonly --no-hostonly-cmdline --omit-drivers "amdgpu radeon nouveau i915 xe" --compress zstd /boot/initrd.img-$k "$k"
chroot root bash -e < /src/build/hooks/88-image-manifest.sh
rm -f root/var/cache/apt/{pkgcache.bin,srcpkgcache.bin}
: >root/etc/machine-id
