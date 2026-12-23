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

For bundle assembly use a disposable apt environment with amd64 and i386
indexes for trixie, sid and experimental. The 520 Debian package hashes are
pinned. Use an authenticated snapshot if the exact versions have rotated out.
The locker script checks both upstream archives before relocating vendor
PAM defaults. Keep the resulting bundle local and trusted.

```sh
bash "$lab/bundle.sh" /tmp/native-build /tmp/native-bundle
```

## Offline test

Run as root in a disposable Linux builder with mount and network namespace
support. Supply the extracted LiveOS/squashfs.img from Beta. The trial
requires an unused destination, simulates removals, then installs offline.

```sh
bash "$lab/trial.sh" /work/squashfs.img /tmp/native-bundle /work/guest
```

Inspect /work/guest.plan. Repack the root with tmp, run and var/tmp contents
excluded. Boot with the matching live kernel and initrd in an offline VM.
After login run session.sh as root inside the guest with the desktop username
(default live). Check Quick Settings, taskbar and tray, Settings, Notes, KWrite,
power menu, Task Manager, restart, password unlock and shutdown.

The initial prism30 trial upgraded 426 packages, added 106 and removed 11.
It left 112 packages at 6.8.4, no installed Plasma 6.3 packages and no
/opt/prism68. Before promotion also test installed-system upgrades, rollback,
sleep and wake on hardware, fingerprint authentication, GPU support, 32-bit
games, and the notification, file dialog and power customizations.
