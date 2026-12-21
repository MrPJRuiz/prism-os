# Prism OS Wayland desktop port

The development profile targets Plasma and KWin 6.8.4, Qt 6.12.1 and Frameworks 6.33.0. The standard Debian 13 build still uses Plasma 6.3.6. The optional image uses a separate desktop runtime. Never extract the SDK stage onto a Debian installation.

## Rebuild the port

From the checkout in WSL with Docker, run

```sh
docker build -t prism-68-sdk -f build/prism-next/Dockerfile build/prism-next
docker run -d --name prism-68-build -v "$PWD:/src:ro" prism-68-sdk sleep infinity
docker exec prism-68-build bash tools/build-prism-next.sh /work
docker cp prism-68-build:/work/stage ./out/plasma-68-stage
```

The Dockerfile describes the rolling SDK used for development. Check the package versions against `out/plasma-68/sdk-packages.txt` before rebuilding. The rolling repositories change. Use a matching SDK snapshot if they have moved. The C++ plugins depend on the exact KWin release, including private device and window switcher headers. Only the pinned upstream source downloads have fixed hashes.

The build script accepts a fresh Linux directory. Set PREPARE_ONLY=1 for a source check, ARCHIVE_DIR to an absolute location containing the archives in `build/prism-next/sources.sha256`, and JOBS to limit compiler concurrency. Staging never upgrades the host. The profile patches a copy of the fork so a Debian stable build can keep its older KWin interfaces.

## What changed

- KWin plugins now use logical outputs, the new frame and input callbacks, device-space clips, EGL contexts and workspace power management. Gestures consume the new pointer event structures. Window drawing propagates the compositor's return value.
- The taskbar uses Plasma's new panel enums and clock. Two small QML modules compile the task and device backends from Plasma's applet sources. These replace private imports that disappeared. KWin provides window highlighting over D-Bus.
- Quick settings and Display read Night Light properties from KWin. The lock screen uses the compositor's virtual keyboard. Settings compares connected screen names and hardware identifiers during display rollback.
- The clipboard library exports symbols only from its producer. The UI library uses typed easing curves and defers row measurements. The screen saver page stays in the resource bundle and loads at runtime because qmlcachegen 6.12.1 crashed on that file.

## Earlier SDK validation

The lab used QEMU/KVM with a Debian kernel, an isolated Arch userspace, KWin's virtual Wayland output and software rendering. It started the shell directly. It had no normal network, systemd login, real monitor, hardware acceleration or full power and storage services. The lock preview used the greeter's testing mode. Steam and 32-bit support and GameMode were initialized with Prism's existing image hook. No games or Steam client were installed for this test.

Fourteen native Prism components and the two QML backends built in the SDK. The six shell tests ran offscreen. All 18 KWin plugins passed dynamic symbol resolution. The SDK stage is a set of build outputs, not an installer or an update repository.

Seven source patches applied without fuzz to the pinned KIO, Plasma Workspace, Qt Base and Qt Declarative sources. The fractional scrolling patch now targets Qt Base. Plasma Integration already uses portalWindowIdentifier. The previous HTTP/2 stream implementation no longer exists. The VM used distribution Qt and KDE libraries, so the patched library builds and behavior still need separate tests.

## Optional Debian installation image

Use the running SDK container and a fresh source-built ISO at `out/prismos-amd64.iso`. Export its independently verified digest as `PRISMOS_BASE_SHA256`. The saved packages in `out/prism-build` must use the current package names. The SDK step records checksums for both the desktop and the component archive used by Settings, Welcome and the shell.

```sh
bash tools/package-prism-next.sh prism-68-build /work/stage
PRISM_NEXT=1 bash tools/repack-prism.sh
docker stop prism-68-build
```

The image includes DKMS 3.5.1. Both ISO build paths use `build/prism-dkms.sh` to verify the upstream source archive and build the Debian package. To prepare an offline build, run `bash build/prism-dkms.sh out --fetch` on a connected machine with Python 3 and copy `out/dkms-3.5.1.tar.gz` into the offline build's `out` directory. The image contains no machine signing key. Driver setup uses the installed machine's key or generates one when needed.

The package step checks the SDK versions, copies the compiled Prism components over the SDK desktop files and sets the ELF interpreter, library paths and Qt directories under /opt/prism68. The installer checks the package database and desktop versions before the ISO is produced. Do not set LD_LIBRARY_PATH globally. The installed user session selects KWin, Plasma Shell, KDED, PowerDevil and the Prism session host using systemd user drop-ins. The session environment prioritizes the new apps and shell data. Mesa, PipeWire and several helpers need compatibility links for paths compiled into the SDK. Debian uses separate multiarch paths.

This is a development bridge. The runtime uses Arch SDK binaries and a private C library. Debian's installer, login infrastructure, startplasma and some services continue to use the Debian stack. Debian package queries still list the 6.3.6 base packages. Check the running session separately.

```sh
dpkg-query -W prism-plasma68
plasmashell --version
kwin_wayland --version
qtpaths6 --qt-version
for app in plasmashell kwin_wayland; do
    pid=$(pgrep -xo "$app")
    readlink "/proc/$pid/exe"
    awk '/libKF6CoreAddons.so|libQt6Core.so/ {print $NF}' "/proc/$pid/maps" | sort -u
done
```

The runtime must be rebuilt to receive security updates to bundled libraries. The SDK inventory is in /opt/prism68/sdk-versions. This is an unsigned development image for VM testing. Native package upgrades, the distribution-specific library patches, full driver coverage, sleep, locking, audio, Steam, controllers, VRR and HDR still require validation before release.

## 0.2 preview verification

See [update inputs](prism-updates.md#build-inputs) before repacking. The preview passed the embedded media check and an offline QEMU/KVM installation to a blank 64 GiB UEFI disk. The installed session used US English. After restarting with networking, Settings reported no pending updates. Both system and user service lists showed zero failed units at that check. Emulated USB testing covered the UEFI live desktop and the BIOS installer welcome screen. These tests do not establish hardware support.

### RC3 build notes

The RC3 profile rebuilds the Debian QML controls and helper binaries. This keeps the Office splash in sync with the source artwork. Office templates use US spelling and currency. The temporary first-boot account skips portal discovery on its private display. The speech timer skips offline downloads and tries again on its next run. The game launcher watcher follows the graphical session lifetime without delaying paths.target.

The test image prism-os-0.2-rc3-amd64.iso has SHA-256 bda50fa6ac6506421f035188d084dfcf602766f8283d08958cb170fe863313bd. The digest identifies the tested file only. Repacking with different timestamps or package inputs changes the digest. The APT simulation with the staged package database reported zero outstanding upgrades, removals or deferred packages. The desktop SDK has a separate package inventory and maintenance cycle.

The lock screen loads the ported QML from /opt/prism68. The 6.8 greeter requires a matching kscreenlocker_worker. That executable uses Debian libpam.so.0 to discover the installed authentication modules and honor the system KDE PAM policy. The Debian greeter and PAM configuration are unchanged. Firmware may still list the installed EFI entry as prismos. During the virtual USB test the serial console logged a missing /boot/ path before the graphical menu. GRUB continued and launched the live desktop using the USB image. For each release, check both a wrong and a correct password on a disposable account, then restart and sign in again. Check the journal for fallback QML, worker errors and service ordering cycles.

RC3 passed a clean Secure Boot install with Microsoft keys in OVMF, password rejection and unlock, reboot, sign-in and an online update check. The lock greeter logged two worker readiness messages at initialization, then authenticated correctly. The installed shell loaded Frameworks 6.33.0 and Qt 6.12.1 from the private runtime. No system or user units were failed after reboot. Legacy BIOS testing stopped at the installer.

### RC4 Windows Mode

The RC4 image bundles the Windows Mode runtime and RDP packages for on-demand installation. Connect to the internet for the remaining Debian dependencies. With Prism defaults, Windows Mode selects Microsoft English (US), the US keyboard, United States home region and Eastern Standard Time. Supported host overrides still apply. A supplied Windows image keeps its own language. Existing guests are left alone.

The test image prism-os-0.2-rc4-amd64.iso has SHA-256 13991ffcf3c7142ec8ee3bd3a28a9598c04ebb81861b84dccaa8720fcae3c842. It passed a clean offline UEFI Secure Boot installation and reboot. After installing the bundled packages online, run python3 tools/test-prism-winmode.py on the installed desktop to generate and inspect temporary setup media. An optional local copy of the Microsoft Windows 11 download page enables the US and UK checksum comparison. This test does not install Windows or execute the guest PowerShell script.

### Prism OS 1.0 Refraction RC1

The local hardware test image is signed through its SHA256SUMS manifest. The public recovery endpoint is separate. RC1 skips the known 0.2 RC4.1 ISO digest to avoid replacing the new recovery copy with that preview.

    605506382b48a5a415144b51c32fa363217b1ab8501b47e81e6305727b371945  prism-os-1.0-refraction-rc1-amd64.iso

The media integrity check and signed recovery verification passed. QEMU/KVM installed offline from a virtual USB device to a blank 64 GiB disk under UEFI Secure Boot. First setup used English (US), America/New_York and no disk encryption. Steam and 32-bit apps and GameMode were enabled. Steam itself still requires installation. The installed recovery copy verified, apt-get check passed and dpkg --audit was empty.

After a disk-only restart and password login, Secure Boot remained enabled with zero failed system and user units. Plasma 6.8.4 loaded Frameworks 6.33.0 and Qt 6.12.1. GRUB reported 2.14-5. Tests also covered 24 wallpaper selections and current stable and beta package index signatures and preferences.

Known observations include a transient missing /boot/ message on the USB serial console before GRUB and the upstream W mark in Settings > System > About. Neither blocked installation. Physical GPU, controller, suspend, networking, anti-cheat and game compatibility still need hardware tests. Windows Mode was not installed in this offline run.

### Prism OS 1.0 Refraction RC2

    c26a972c041b5318af9f512c6d20f31900684d1b3fb8060565f0ca24c2502406  prism-os-1.0-refraction-rc2-amd64.iso

The EFI partition forwards GRUB to the ISO menu. A virtual USB boot no longer logged the missing /boot/ message. USB and optical media reached the menu under UEFI Secure Boot. The signed checksum, media check, signed recovery files and installed recovery verification passed.

A clean offline QEMU/KVM installation to a blank 64 GiB disk completed. On the first disk boot the firmware restored the Debian EFI entry under EFI/prismos and restarted once. The following restart went directly to login. Secure Boot remained enabled and no system or user services failed. Settings and Store showed the Prism mark using the packaged Plasma runtime 6.8.4-1+prism9.

Run python3 tools/prism-hardware-check.py as the desktop user for local checks. The VM reported software Vulkan, KVM access, 32-bit support, TPM 2.0, IOMMU, kernel lockdown and signed drivers. The Epic service was absent and its startup configuration inactive. No game, real GPU or Windows guest was tested. Windows Mode generated setup media with the US keyboard, US English and Eastern time using the image’s setup code.

### Prism OS 1.0 Refraction RC3

    21f177f53183a88af0e19fc6fdcb68e994d2660db8e2ec9cfb0896c15c5add4d  prism-os-1.0-refraction-rc3-amd64.iso

A clean offline installation on a blank 64 GiB QEMU/KVM disk with Secure Boot enabled registered Boot0003 Prism OS before the installer restarted. The firmware started EFI/prismos/shimx64.efi once and went directly to first-run setup. No boot entry restoration or second restart occurred. The installed system reported Secure Boot enabled and BootCurrent 0003. The numeric ID depends on the machine.

Running the registration helper again and refreshing GRUB preserved the existing entry and order. Selecting Prism OS in the firmware boot menu returned to login. A second test with an empty OVMF variable store and a disk snapshot reached login using the signed fallback path without a restoration restart. In that case the firmware displayed its generic disk name. This test does not rename entries on existing computers.

Run python3 -B tools/test-prism-efi.py for the simulated registration and fallback tests.
