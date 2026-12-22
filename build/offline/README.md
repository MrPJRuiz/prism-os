# Standard and Offline release media

Use fresh staging directories for every release. Both editions use the same
tested amd64 root, kernel, installer, firmware and boot files. Only Offline
carries the local repository and pinned compatibility tools.
The payload includes Valve's Steam Linux Runtime 4 archive alongside GE-Proton.
Refresh both from the same checkout. Media preparation verifies the runtime
checksum before packaging, and first login checks it again before extraction.

### Installed Beta test PC, December 22, 2026

`beta-live.tsv` locks the 167 packages reviewed for the existing amd64
Beta installation with i386 gaming libraries and NVIDIA 620.85.02. This
is a separate test overlay. The media builder continues to use its own
locks. Keep the archive with the build artifacts. Debian mirrors alone
cannot reconstruct the locally compiled packages.

From the checkout, extract `out/beta90/beta-live.tar` into a fresh staging
directory. Its SHA-256 is
`1c2b6ed8c8c88c2e6e7d7b1802eacb22244614f34903a78fac61fdf094b78dbe`.
Verify and simulate before installing on a matching Beta snapshot.

```sh
python3 build/offline/beta-refresh.py pool build/offline/beta-live.tsv --pool "$stage/pool"
apt-get -s --no-remove --no-install-recommends install "$stage"/pool/*.deb
```

The installed PC also received the two updated prismos-base drop-ins
for getty and lvm2-monitor directly. The archived packages do not include
the base metapackage. Use the matching Beta sources for those files.
Check the signed fallback, boot partition free space and rollback entry
before reboot. After restarting on the 7.4 test machine, run
`sudo bash build/offline/check-beta-live.sh` and run the Settings smoke
test as a regular user. Do not use this hardware-specific overlay on
release media. A fresh root needs a separate dependency resolution.

* Mesa 26.3.3 uses the Debian 26.1.6 backport packaging with per-driver
  drirc files split across the GL and Vulkan packages. Keep libdrm
  2.4.134, libudev1 263 and Vulkan loader 1.4.372 in sync on both
  architectures. Plasma's isolated SDK has its own Mesa and Vulkan loader.
* systemd 263, PipeWire 1.6.12 and BlueZ 5.88 were rebuilt from Debian
  source against the Debian 13 base. No rolling suite is enabled on the PC.
* Python 3.15.3 uses altinstall under /opt/prism/python3.15. Use
  python3.15 for new environments. Debian's python3 retains the ABI
  used by python3-apt and the desktop tools.
* The Debian-signed 7.3.10 image is paired with matching headers and
  an isolated GCC 16 for DKMS. Keep the kernel signing key and the
  DKMS signing key enrolled. Check module signatures before trying it.

### Beta dependency refresh

For Beta only, use a disposable chroot with the Beta sources, i386 enabled,
a temporary policy-rc.d and working DNS. Copy beta-refresh.py and
beta-system.tsv into /tmp there. Before exporting dpkg status, run

```sh
DEBIAN_FRONTEND=noninteractive python3 /tmp/beta-refresh.py install /tmp/beta-system.tsv
```

For a disconnected rebuild, append `--pool /path/to/verified/debs`.
This checks package names, architecture, version and SHA-256. Keep the
Debian archive and security sources enabled for future security fixes.
Refresh the locks when changing the base. The locks apply at image build
time only. Remove the temporary build inputs before sealing the image.
Use Plasma package revision prism23 or newer and the current Graphics
tools. Re-run 88-image-manifest.sh after package installation.

Set `PRISMOS_PACKAGES_CHANNEL=beta` for dependencies.sh in the dependency
builder. This adds the matching 32-bit libraries. Use a fresh payload and
pass beta as the fifth media.sh argument. The Beta preflight checks both
manifests before preparing either edition.

### Media preparation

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
4. For each edition (standard and offline), run
   `bash /src/build/offline/media.sh "$PWD" "$edition" "$rev" prepare`.
   Use the eight-character revision of the staged system. Keep root and
   extra immutable after preparation because the offline copy uses hard links.
   Sign /out/$edition-reset.sha256 externally with a detached .sig signature.
5. Run the same media command with pack in place of prepare. It expects
   Prism's GRUB tools under /work/boottools and an export mount at /out.
   Verify both ISO checksums, sign each .iso.sha256 file separately and test
   offline boots before updating the preview links.

Repeat the disconnected Steam first-boot and Proton first-login tests for
each new dependency set. Recheck the latest driver branch, templates and
matching kernel headers together whenever the image kernel or GPU pins change.
Keep the normal online path for other drivers and kernel versions.

### Beta Graphics media

Use an isolated amd64 Debian 13 builder. Keep the Debian-signed kernel, shim,
MokManager and GRUB in the live tree and EFI package pool. The signed kernel
also remains installed for recovery. Do not copy a developer's DKMS keys,
EFI variables or signed local kernel into the image.

1. Enable signed Debian sid source indices only. In an empty directory run
   `bash build/offline/graphics-tools.sh OUT` using the repository's absolute
   path. Install the source build dependencies from Debian 13, including
   curl, libefivar-dev, libefiboot-dev, libpopt-dev, libkeyutils-dev, gcc-multilib,
   binutils-dev, help2man and gnu-efi. Install the resulting mokutil,
   efibootmgr and sbsigntool packages into the staged Beta root alongside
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
3. Stage the reviewed offline repository as above for both editions.
   Refresh the image manifest and run media.sh prepare with the beta suite.
   The Standard edition includes the driver and DKMS dependencies too.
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
