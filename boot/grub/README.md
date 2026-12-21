# Prism OS boot menu preview

This x86-64 UEFI test image starts the **Debian 13.8 installer**. Use an
isolated VM with Secure Boot off. The image is unsigned. An installed system
will still have Debian's desktop and bootloader. No host EFI changes are needed.

The [GNU GRUB 2.14](https://ftp.gnu.org/gnu/grub/) patch enables three tiles
when the configuration sets `prism_tiles`. Left and Right select a tile.
Enter starts it. The eight-second timer opens the graphical installer unless
interrupted. The other entries start text installation and graphical rescue.
The reference gallery's Windows and restore tiles are omitted because this
is installation media with no existing systems or snapshots to select.

## Rebuild

Use a disposable Linux build environment with the GRUB source build
dependencies, Node.js, DejaVu Sans, grub-mkfont, unicode.pf2, xorriso,
mtools and dosfstools. Keep this source directory accessible as `$src`.
Use the GNU 2.14 release tarball and verify its signature before building.
The following commands assume a fresh build directory. Install only inside
the disposable environment. Do not run grub-install.

```bash
set -eu
work=$PWD
tar xf grub-2.14.tar.xz
cd grub-2.14
patch -p1 < "$src/tiles.patch"
./configure --with-platform=efi --disable-werror --disable-grub-mkfont \
  --disable-grub-mount --disable-nls
make -j4
make install
cp /usr/share/grub/unicode.pf2 /usr/local/share/grub/
cd "$work"
node "$src/art.mjs" "$work/art"
xorriso -osirrox on -indev debian-13.8.0-amd64-DVD-1.iso -extract / "$work/dvd"
bash "$src/build-iso.sh" "$work/dvd" "$work/art" "$work/prism-grub-2.14.iso"
```

## Reference and verification

We completed an offline, encrypted Prism OS installation and tested first
start, a normal restart and its optional startup manager. See the
[VM observations and Prism design goals](../startup.md). This ISO covers
the installer boot menu only.

The local test environment used KVM, OVMF and an isolated Debian build of
QEMU 11.1.4, the newest package in the checked Debian index. Upstream QEMU
11.2.0 was newer. This tooling exception does not affect the ISO payload.
