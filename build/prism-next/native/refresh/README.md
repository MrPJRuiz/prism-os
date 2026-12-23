# Beta refresh for the native Plasma 6.8.4 trial

Use disposable build roots only. These scripts target the [RC6 lab](../README.md).
They do not configure or publish an update repository. Do not run apply.sh
against an installed OS.

## Rebuild

Enable authenticated Debian source and binary indexes for sid and trixie.
Use the matching snapshot if a version has rotated out. Install build-essential,
devscripts, debhelper, dpkg-dev, ca-certificates, curl, patch and pkgconf.
Mount the checkout read-only, keep the build directories on a Linux filesystem
and use absolute paths. Run from the repository root.

```sh
lab=$PWD/build/prism-next/native
r=$lab/refresh
bash "$r/sources.sh" /build/sources
for p in live speech sddm calamares rdp eds office; do
    bash "$r/build.sh" /build/sources "$p" "/build/$p"
done
bash "$r/verify-office.sh" /build/office/libreoffice
bash "$r/office-ui.sh" /tmp/native-bundle /build/office/libreoffice /build/ui
bash "$r/shell.sh" /tmp/native-bundle/debs/prismos-shell_*.deb /build/live
```

Run the client build with the prerequisites in the parent instructions.
Install the rebuilt FreeRDP libraries and development packages in the client SDK.
Use a fresh sid root for each graphics architecture with the corresponding
native compiler, cmake and ninja-build. Pass the architecture's output
directory to graphics.sh.
Build Mail in a fresh amd64 SDK with the EDS output available. The Qt 6.11
build uses the same HTML libraries as the image. Run graphics.sh once in
each architecture's root.

```sh
apt-get install /build/rdp/{libfreerdp3-3,libfreerdp-client3-3,libfreerdp-server3-3,libwinpr3-3,freerdp3-dev,libwinpr3-dev}_*.deb
bash "$lab/clients.sh" /build/clients --freerdp335
bash "$r/mail.sh" /build/eds /build/mail
bash "$r/graphics.sh" /build/sources "/build/gpu-$(dpkg --print-architecture)"
```

Collect those output directories in the multiarch bundle builder. Enable
trixie-backports as well as the parent lab's indexes. The bundle includes an
optional Windows mode client. Only upgrade it where already installed.

```sh
bash "$r/bundle.sh" /tmp/native-bundle /build/{live,speech,sddm,calamares,rdp,eds,office,ui,mail,clients,gpu-amd64,gpu-i386}
bash "$lab/trial.sh" /tmp/beta.squashfs /tmp/native-bundle /tmp/test-root
chroot /tmp/test-root bash -s <"$r/runtime-check.sh"
```

The trial checks local build names, archive digests, exact removals, installed
versions, dependency integrity and linkage. Keep the bundle and checksums
together in trusted storage. To reuse already fetched Debian archives, set
`PRISM_ARCHIVE_CACHE` to an absolute path containing `pool/` and `graphics/pool/`.
Both paths are verified against the same manifests.

Core Python and ICU changes require the matching
speech wheel, Calamares and Evolution libraries. BlueZ 5.88 stays paired with
Prism Mail's address book ABI. GTK 3 and Qt 6 compatibility modules still have
consumers. The SPIR-V translator is a build dependency only.

## VM checks

Run the parent session and app checks. Run audio.sh as the desktop user only
in a disposable guest with emulated playback and capture. Request a screen
stream and verify a Prism Capture recording. Test both Vulkan architectures
with software rendering and again on real graphics hardware. Check the installer
in both live modes and change keyboard layouts before entering any disk password.
The live user reads the boot layout and receives KDE layout changes without
writing to Debian's read-only locale service.
For example, boot with `prismos.lang=fr_FR prismos.mode=install`. Verify
the active layout on the user's bus with
`qdbus6 --literal org.kde.keyboard /Layouts org.kde.KeyboardLayouts.getLayoutsList`.

Launch Mail and Calendar in a non-English locale, switch to People and verify
that reminders exit cleanly on an empty profile. Test Exchange and IMAP with
test accounts before promotion. Check Write, Tables and Slides in a fresh
profile and with existing documents.
Inspect ribbon controls, formula entry, status bars, taskbar grouping, open and
save dialogs, translations, presenter mode, recovery and document round trips.
The patch reversal check covers source inclusion. It cannot verify interactive
behavior. Test actual Bluetooth devices, suspend, screen sharing clients,
Windows mode, 32-bit games and offline upgrades before promotion.
