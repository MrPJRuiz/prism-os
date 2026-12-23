# Refraction RC6 media

Build one Standard amd64 image per channel in independent staging directories.
The installer caches the signed graphics repository for driver setup. Steam,
Proton and game runtimes download on demand. Keep the driver cache separate
from the game archives. There is no standalone offline edition.

Start with a Debian 13 root, signed 7.3.4 live kernel and matching headers in
the driver repository. Build the general Linux 7.4 payload with linux74.sh
and copy linux.deb into root/usr/share/prism-beta-graphics/. This internal
path is shared. Only RC6 media enable the payload for Stable, and installation
requires the source and target channels to agree.

Use rc6-system.tsv for the shared system libraries. The older beta-live.tsv
includes the test machine's separate Debian 7.3.10 fallback and GCC 16.
Do not install that overlay on release media. Use beta-refresh.py check
with the RC6 lock and beta-refresh.py pool with beta-gaming.tsv. Rebuild the
Prism packages and matching Plasma runtime together. Preserve Debian's
Python ABI for APT and the installer. Python 3.15 is available as python3.15.

## Media preparation

For Beta, export `PRISMOS_PACKAGES_CHANNEL=beta` in both the dependency and staging containers. The dependency step uses the pinned NVIDIA inputs to build the amd64 and i386 packages in `/payload/prebuilt`. Only the signed package repository and supported GPU list go on the Beta image. DKMS builds and signs the modules on the destination PC.

For the Beta 1691 refresh, supply the signed cache in `extra/usr/share/prism-offline` with headers matching the live kernel from `build/iso/beta/boot-stack.sha256`. The refresh validates the signed index and package hashes before replacing the earlier cache. Run `bash build/offline/check-prebuilt.sh ROOT/usr/share/prism-offline ROOT/usr/share/keyrings/prism-archive.asc` to check it independently.

1. Mount the checkout at /src. In a disposable Debian 13 container with
   network access, copy the staged root's var/lib/dpkg/status to /tmp/status,
   its prismos-newer APT preferences into /etc/apt/preferences.d and its
   Valve keyring to /usr/share/keyrings/steam.gpg. Supply the verified NVIDIA
   Debian 13 archive keyring at /tmp/nvidia-debian13.gpg. Use an empty /payload.
2. Run `python3 /src/build/offline/fetch.py /payload` followed by
   `bash /src/build/offline/dependencies.sh "$kernel" /payload`. Set kernel
   to the exact image kernel release, including the architecture suffix.
3. In the isolated image builder, use a work directory with the staged
   system in root/ and the extracted hybrid ISO files in tree/. Run
   `bash /src/build/offline/stage.sh "$PWD/extra" /payload "$kernel"`.
   Clear-sign extra/usr/share/prism-offline/repo/Release with the Prism
   Archive key outside the builder and place InRelease alongside Release.
4. Run `bash /src/build/offline/media.sh "$PWD" standard "$rev" prepare "$suite"`
   with the eight-character source revision and either beta or stable.
   Sign /out/rc6/$suite-reset.sha256 externally with a detached .sig.
5. Repeat with pack in place of prepare. Verify the ISO checksum and signature,
   boot with networking and test installation before publishing.

### Graphics media

Use an isolated amd64 Debian 13 builder. Keep the Debian-signed kernel, shim,
MokManager and GRUB in the live tree and EFI package pool. The signed kernel
also remains installed for recovery. Do not copy a developer's DKMS keys,
EFI variables or signed local kernel into the image.

1. Enable signed Debian sid source indices only. In an empty directory run
   `bash build/offline/graphics-tools.sh OUT` using the repository's absolute
   path. Install the source build dependencies from Debian 13, including
   curl, libefivar-dev, libefiboot-dev, libpopt-dev, libkeyutils-dev, gcc-multilib,
   binutils-dev, help2man and gnu-efi. Install the resulting mokutil,
   efibootmgr and sbsigntool packages into the staged root alongside
   the rebuilt base, installer and settings packages. Use the supported
   Debian 13 OpenSSL 3.5 line and Prism DKMS 3.5.1.
2. In a second empty directory run
   `bash /src/build/offline/linux74.sh CONFIG linux-7.4.tar.xz OUT linux_7.3.10-1.debian.tar.xz`.
   CONFIG is the signed live kernel's Debian amd64 config. Use the kernel.org
   final archive and Debian's source packaging diff. This builds a broad
   hardware configuration with Debian's EFI lockdown patches and the
   [Beta firmware compatibility fixes](../../docs/beta-firmware.md). The build needs
   the normal kernel build dependencies including libelf-dev, libssl-dev,
   flex, bison, bc, kmod, zstd, patch and rsync. Discard the build key with
   the disposable builder. Only stage OUT/linux.deb at
   `root/usr/share/prism-beta-graphics/linux.deb`. Never reuse the kernel
   release string for different binaries or module signing keys.
3. Stage the reviewed local driver repository with DKMS dependencies.
   Refresh the image manifest and run media.sh prepare with the matching
   suite. The package lock check is read-only on Stable.
   Confirm an empty /var/lib/dkms in the media. Run
   `python3 packages/prismos-installer/tests/test_graphics.py`.

Graphics lists PCI display and 3D controllers plus additional DRM adapters
visible to the live session. Model names come from local PCI and AMD ID
databases. Check that a hybrid laptop lists both GPUs, that identical cards
have distinct addresses and that audio functions and monitor connectors
do not appear. Devices disabled by firmware may be absent. Where the live
kernel has no bound AMD or Intel driver, the page lists the bundled options.

On a fresh installation, Graphics selects NVIDIA 620 when every NVIDIA
display controller is supported. A legacy or unknown NVIDIA card keeps
all NVIDIA cards on the built-in driver path. AMD and Intel use the
included kernel drivers and Mesa. With Secure Boot on, save the eight digits.
Only installations using NVIDIA 620 need the additional driver certificate.
On reboot
press a key within 30 seconds, select Enroll MOK, Continue, Yes, enter the
code once and reboot. The kernel signing key is discarded. The separate
module-only key stays on the machine for DKMS rebuilds.

Test with OVMF and enrolled Microsoft keys. Verify both certificates with
mokutil --test-key against /var/lib/prismos/boot-keys/*.der, kernel lockdown,
uname -r, and modinfo for both kernel releases. Repeat without pressing a key.
Enrollment uses BootNext with copies of the installed signed shim, MokManager
and GRUB in EFI/prismos-mok. Skipping or timing out should go directly to
the signed Debian kernel with no signature rejection. A completed enrollment
reboots to the usual loader. Check the permanent boot order is unchanged.
Firmware that refuses a one-time entry or already has another BootNext
request should defer enrollment. Check Secure Boot remains enabled and use
sudo prism-enroll in a
terminal to request a new code. A pending unrelated request must be resolved
first. Also test with Secure Boot off and verify that no code is requested.
Physical NVIDIA validation requires an actual supported GPU and nvidia-smi.
