# Prism OS 1.0 Refraction RC5

Build **1677** · AMD64 · ISO source revision `f25f9121` · Release candidate for fresh-install testing

| Edition | Download | Verification |
| --- | --- | --- |
| Standard | [3.33 GB ISO](https://sysvoid.com/updates/prism/preview/f25f9121/prism-os-1.0-refraction-rc5-f25f9121-standard-amd64.iso) | [SHA-256](https://sysvoid.com/updates/prism/preview/f25f9121/prism-os-1.0-refraction-rc5-f25f9121-standard-amd64.iso.sha256) · [Signature](https://sysvoid.com/updates/prism/preview/f25f9121/prism-os-1.0-refraction-rc5-f25f9121-standard-amd64.iso.sha256.sig) |
| Offline | [5.09 GB ISO](https://sysvoid.com/updates/prism/preview/f25f9121/prism-os-1.0-refraction-rc5-f25f9121-offline-amd64.iso) | [SHA-256](https://sysvoid.com/updates/prism/preview/f25f9121/prism-os-1.0-refraction-rc5-f25f9121-offline-amd64.iso.sha256) · [Signature](https://sysvoid.com/updates/prism/preview/f25f9121/prism-os-1.0-refraction-rc5-f25f9121-offline-amd64.iso.sha256.sig) |

Both editions install Prism OS without internet. Standard downloads gaming components during setup. Offline includes Steam, GE-Proton, 32-bit libraries and an optional NVIDIA driver for supported hardware. Connect for Steam sign-in, client updates, missing runtimes and game downloads.

Back up your files before installing. Flash the ISO with Etcher to an 8 GB or larger USB drive. Check the USB target in Etcher and the installation disk in Prism. The default install erases the selected disk.

## What changed since build 1676

- Prism adds detected Proton apps to Start and the desktop. Shortcuts reopen the installed program in its original Proton environment.
- Recognized installers in the same folder get separate environments.
- **Settings → Apps → Installed apps** opens the Windows uninstaller. Removing a whole dedicated installation also moves any games and saves inside it to the Recycle Bin.

See the [Proton app guide](https://www.sysvoid.com/prism-os-guide/#proton-apps) for installation and removal steps. Some custom paths or shortcuts requiring extra arguments may be missed.

## Verification and testing

Both images passed the embedded media check and booted to the installer in UEFI virtual machines. Offline had no network adapter. The hosted copies matched the local SHA-256 hashes. The [Prism archive key](https://updates.sysvoid.com/prism/prism-archive.asc) signed each checksum.

Five tests used a simulated Proton runtime to check shortcut creation, relaunch, cancellation, removal and protection of shared installations. Fresh installation on physical hardware and a full Battle.net install, relaunch and uninstall remain to be tested.
