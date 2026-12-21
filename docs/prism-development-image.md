# Prism OS 0.1 legacy development image

The current 0.2 preview uses the [Plasma Next profile](plasma-68-port.md). This page records the original baseline.

The local x86-64 ISO is based on the Prism OS beta image with SHA-256
`3a67fbb813b1ff82eb04f2479417db6938d18de6986af61223cc10ea80347d17`.
The developer image uses rebuilt packages from this fork, patched Calamares,
Debian GRUB 2.14-5 and the matching Debian-signed EFI package. Its own
reset manifest is unsigned. It is intended for an isolated VM. The offline
UEFI VM completed installation and rebooted into Prism OS with Secure Boot
off. A separate legacy BIOS VM reached GRUB. Secure Boot and a complete
BIOS installation remain untested.

The legacy binary inputs belong to the old package namespace. Use the original tagged source for archival builds. Start new images with the source build.

The live root holds grub-common and grub2-common. The installer pool holds
the firmware-specific packages. Keeping grub-pc and grub-efi-amd64 separate
avoids their mutual conflict. The GRUB package set came from Debian sid
through APT and uses libefivar and libefiboot 39 from trixie-backports.
This historical image predates the current package and EFI namespace.

## Desktop compatibility

| Component | In image | Target checked |
| --- | --- | --- |
| Plasma | 6.3.6 | [6.8.4](https://download.kde.org/stable/plasma/6.8.4/) |
| Qt | 6.8.2 | [6.12.1](https://download.qt.io/official_releases/qt/6.12/6.12.1/) |
| Frameworks | 6.13.0 | [6.33.0](https://download.kde.org/stable/frameworks/6.33/) |

The APT simulation in `out/desktop-upgrade-check.log` fails because the shell
and overlays require Plasma below 6.4. Debian sid also trails the target
versions. The source checks in `out/prism-build/desktop-port` cover KIO,
Plasma Workspace, Plasma Integration and three Qt modules. Only the print
preview patch applied unchanged in a zero-fuzz dry run. The Wayland input code
moved into Qt Base. Even after mapping its new path, several hunks failed.

A desktop port needs a matching Qt toolchain and private headers, Extra CMake
Modules and Frameworks, Plasma and KWin built together, and rebuilt plugins.
Review each patch against upstream behavior before retaining it. Test the
shell, overlays, dialogs, input and graphical setup together before changing
the package upper bounds. Removing the bounds alone would skip those checks.
