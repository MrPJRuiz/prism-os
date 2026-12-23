# Single-runtime Plasma 6.8.4 Beta trial

This is an isolated image test for the RC6 Beta live filesystem. The default
ISO, update repositories and private SDK build stay separate. Do not run a
sid or experimental upgrade on an installed machine. The test replaces glibc
on both architectures and supersedes Prism patches in Qt, KIO, libinput and
the workspace. Audit those patches before making this the release path.

## Rebuild

Use a disposable amd64 Debian sid build root with experimental enabled.
Prefer experimental only for the Plasma 6.8.4 packages and plasma-version.
In the test, kwin-dev was 4:6.8.4-3, Qt was 6.11.2 and Frameworks was 6.32.
Install these build dependencies with recommendations disabled.

```sh
apt-get install --no-install-recommends \
    build-essential cmake debhelper qt6-base-dev qt6-declarative-dev \
    kwin-dev libkf6config-dev libkscreen-dev libkf6windowsystem-dev libkf6kio-dev \
    libkf6globalaccel-dev libinput-dev pkgconf qt6-tools-dev qt6-l10n-tools \
    qt6-shadertools-dev libwayland-dev plasma-wayland-protocols liblayershellqtinterface-dev libkf6guiaddons-dev \
    libkf6dbusaddons-dev unicode-data unicode-cldr-core libksysguard-dev libkf6service-dev \
    extra-cmake-modules git \
    libdrm-dev libepoxy-dev libxkbcommon-dev libkglobalacceld-dev libvulkan-dev \
    libkf6kcmutils-dev libkf6sonnet-dev libkf6networkmanagerqt-dev libpackagekitqt6-dev \
    libcups2-dev libsdl2-dev libpwquality-dev libpolkit-qt6-1-dev imagemagick \
    librsvg2-bin python3-pil breeze-cursor-theme libhivex-dev libplasma-dev \
    libplasmaactivities-dev libplasmaactivitiesstats-dev plasma-workspace-dev \
    libkf6xmlgui-dev libkf6notifications-dev
```

Put upstream 6.8.4 release archives in /tmp as kwin.tar.xz,
plasma-desktop.tar.xz and plasma-workspace.tar.xz. The build verifies them
against the parent directory's sources.sha256. From the repository root run

```sh
lab=build/prism-next/native
bash "$lab/build.sh" /tmp/kwin.tar.xz /tmp/native-build
```

Build the FreeRDP packages in a disposable sid build root with devscripts,
deb-src enabled and current APT indexes. The shared-drive patch must apply.
Build the clients using the same Qt 6.11.2 version as the image. Use the
2.1.0-1 QTermWidget headers from trixie to match the Prism runtime. Install
the extra client build dependencies in the build root.

```sh
bash "$lab/freerdp.sh" /tmp/native-rdp
apt-get install --no-install-recommends qt6-base-private-dev libmpv-dev \
    wayland-protocols freerdp3-dev libwinpr3-dev qtkeychain-qt6-dev \
    libutf8proc-dev libqtermwidget-dev=2.1.0-1 libqtermwidget6-2=2.1.0-1 \
    qtermwidget-data=2.1.0-1
bash "$lab/clients.sh" /tmp/native-clients
```

Build the Qt 6 keyboard and theme in a disposable native builder with sid
and experimental source indexes. Install all development dependencies before
configuring Settings so CMake sees the final 6.8.4 libraries. Include the
virtual keyboard runtime plugin for the compositor tests.

```sh
apt-get -t experimental build-dep --no-install-recommends plasma-keyboard=6.8.4-1
apt-get install --no-install-recommends qt6-virtualkeyboard-plugin xvfb xauth \
    libx11-dev libxext-dev qt6-tools-dev git
bash "$lab/keyboard.sh" /tmp/native-qt6
bash "$lab/kvantum.sh" /tmp/native-kvantum
cp /tmp/native-kvantum/qt-style-kvantum{,-themes}_*.deb /tmp/native-qt6/
```

For bundle assembly use a disposable apt environment with amd64 and i386
indexes for trixie, sid and experimental. The Plasma and application stages
pin 520 and 126 Debian archives respectively. Use an authenticated snapshot
if the exact versions have rotated out.
The locker script checks both upstream archives before relocating vendor
PAM defaults. Keep the resulting bundle local and trusted.

```sh
bash "$lab/bundle.sh" /tmp/native-build /tmp/native-bundle /tmp/native-rdp /tmp/native-clients /tmp/native-qt6
```

Use the [refresh instructions](refresh/README.md) to add the final packages
before running the offline test. The earlier layers are intermediate build
inputs. Only the final filesystem is for testing.

## Offline test

Run as root in a disposable Linux builder with mount and network namespace
support. Supply the extracted LiveOS/squashfs.img from Beta. The trial
requires an unused destination, simulates removals, then installs offline.

```sh
bash "$lab/trial.sh" /work/squashfs.img /tmp/native-bundle /work/guest
```

Inspect /work/guest.plan, /work/guest.updates.plan and /work/guest.qt6.plan.
Repack the root with tmp, run and var/tmp contents
excluded. Boot with the matching live kernel and initrd in an offline VM.
After login run session.sh as root inside the guest with the desktop username
(default live). Run apps.sh as that user. Check Quick Settings, taskbar and tray, Settings, Notes, KWrite,
power menu, Task Manager, restart, password unlock and shutdown.

The initial prism30 transition upgraded 426 packages, added 106 and removed 11.
The next stage replaces the old FFmpeg, Poppler and Boost dependencies,
upgrades KeePassXC to Qt 6, and retires Frameworks 5. It removes Brave,
Spectacle and Plasma System Monitor only from this disposable image. Keep
Kate for development, KWrite for text, Gwenview for photos and Okular for
formats beyond PDF. The refresh moves APT and Calamares to system Python
3.14, keeps standalone Prism Python 3.15 and moves the partition tools to
libkpmcore13.

The Qt 6 step upgrades Settings, Desktop and the two Kvantum packages,
adds Plasma Keyboard 6.8.4 and removes exactly the 32 packages in qt5.list.
Qt6Core5Compat and the Qt5Compat graphical effects import run on Qt 6.
The keyboard patch reads Plasma's layout directories and writes enabledLocales
in plasmakeyboardrc. The layoutLocale extension follows physical layout
changes. Check Accessibility → Keyboard languages, select US English and
French and type in KWrite using touch. Verify QWERTY and AZERTY, then tap
the lock screen password field to check the keyboard. Existing Maliit
language preferences and layouts without Plasma equivalents need separate
upgrade testing before rollout.

The second stage expects the unpatched Debian Office baseline. Do not replace
a Prism-patched Office build with stock packages. The optional Windows mode
client is upgraded only when present. Test it on a Windows mode system.
Before promotion also test installed-system upgrades, rollback,
sleep and wake on hardware, fingerprint authentication, GPU support, 32-bit
games, and the notification, file dialog and power customizations.
