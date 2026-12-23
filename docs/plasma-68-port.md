# Prism OS Wayland desktop port

The development profile targets Plasma and KWin 6.8.4, Qt 6.12.1 and Frameworks 6.33.0. The standard Debian 13 build still uses Plasma 6.3.6. The optional image uses a separate desktop runtime. Never extract the SDK stage onto a Debian installation.

## Beta session migration

Starting with prism-plasma68 6.8.4-1+prism30, the user services for KSMServer,
session restore, KSplash, KRunner, GTK menus and XEmbed tray icons use the
private runtime. Revision prism31 adds Wayland startup, accessibility,
activities, system statistics, the KDE portal, logout and shutdown. Rebuild
prismos-shell 0.1.122, prismos-live 0.1.6, prismos-setup 0.1.16,
prismos-desktop 0.1.86, prismos-settings 0.1.306 and prismos-branding 0.1.279
together. The shared launcher selects the private
compositor for installation, recovery and first boot when prism31 is present.
The same launcher selects the live wrapper and preserves `--locale1`.

The SDK packaging step also produces `ocean-sound-theme.deb`. Install it
alongside the runtime so the Debian and private applications share the 6.8.4
sounds. On a fresh Beta image, Prism Capture and Task Manager replace the
duplicate Spectacle and Plasma System Monitor apps. The image builder removes
those two packages from reused roots only. Package upgrades leave existing
installs alone. Verify that Performance and cooling opens Task Manager on
Performance and that Meta+Print saves a screenshot.

After a Beta Wayland login, run `bash tools/test-plasma68-session.sh` as the
desktop user. Repeat after reboot. It activates KRunner, checks the executable
and mapped Qt libraries of each migrated service and checks the exit status
of the splash and restore jobs. Test both the live and installed sessions.

Test the seven-action Prism power menu from the desktop. Open Task Manager,
then restart and shut down through the menu in separate runs. Avoid activating
org.kde.Shutdown purely for introspection before the test. The greeter exits
when that service is already running.

Run `python3 tools/check-plasma63-retirement.py` as root inside a disposable
Beta installation. It inventories the tracked sources, lists reverse
dependencies and asks APT to simulate removal. It exits unsuccessfully while
any tracked 6.3 packages remain. The Debian user units, activation files,
KWin plugin ABI and system Qt clients still require migration. Test installed
upgrades, first boot, recovery, locking, sleep, networking and physical hardware
before retiring the Debian stack.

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

For the current installation images, see [Refraction RC6](rc6.md).
