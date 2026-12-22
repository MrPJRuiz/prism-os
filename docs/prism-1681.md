# Prism OS 1.0 Refraction RC5.2

Build **1681** · AMD64 · December 21, 2026 · Media revision `5f1e3001` · Build commit `2a6a56ed`

**Fresh installation required.** Moving from RC5.1 or earlier? Back up your files and install from USB. RC5.2 uses new package names and a separate update archive. Switching channels on an older installation won’t upgrade it to RC5.2.

| Edition | Download | Verification |
| --- | --- | --- |
| Standard | [3.56 GB ISO](https://sysvoid.com/updates/prism/preview/5f1e3001/prism-os-1.0-refraction-rc5.2-5f1e3001-standard-amd64.iso) | [SHA-256](https://sysvoid.com/updates/prism/preview/5f1e3001/prism-os-1.0-refraction-rc5.2-5f1e3001-standard-amd64.iso.sha256) · [Signature](https://sysvoid.com/updates/prism/preview/5f1e3001/prism-os-1.0-refraction-rc5.2-5f1e3001-standard-amd64.iso.sha256.sig) |
| Offline | [5.49 GB ISO](https://sysvoid.com/updates/prism/preview/5f1e3001/prism-os-1.0-refraction-rc5.2-5f1e3001-offline-amd64.iso) | [SHA-256](https://sysvoid.com/updates/prism/preview/5f1e3001/prism-os-1.0-refraction-rc5.2-5f1e3001-offline-amd64.iso.sha256) · [Signature](https://sysvoid.com/updates/prism/preview/5f1e3001/prism-os-1.0-refraction-rc5.2-5f1e3001-offline-amd64.iso.sha256.sig) |

Both editions install the same Debian 13 desktop with Plasma and KWin 6.8.4, KDE Frameworks 6.33, Qt 6.12.1 and GRUB 2.14.

- **Standard** downloads the gaming components after installation.
- **Offline** bundles Steam, Steam Linux Runtime 4, GE-Proton, 32-bit libraries and an optional NVIDIA driver for supported cards. Connect later for the Easy Anti-Cheat fix, Steam sign-in, updates and game downloads.

Use an 8 GB or larger USB drive. Flashing erases the USB drive. The default installation erases the selected target disk. See the [installation guide](https://www.sysvoid.com/prism-os-guide/#install).

![Start on RC5.2](https://sysvoid.com/updates/prism/preview/5f1e3001/start.webp)

## What changed since RC5.1

- Prism OS uses its own package names, service identifiers, desktop components and EFI boot path. The installer and recovery tools use these names throughout.
- RC5.2 has separate signed Stable and Beta indexes. The new recovery endpoint serves the signed Standard image. Existing RC5.1 installations keep their previous archive.
- The media build checks for legacy identifiers and verifies the matching Settings, Welcome and shell payloads. The desktop also includes the keyring required by Brave.
- A package installation check guards against replacing boot files owned by a previous installation.

## Verification

Download the ISO, checksum, signature and [Prism archive key](https://updates.sysvoid.com/prism/prism-archive.asc) into one directory. Inspect the key with `gpg --show-keys --fingerprint prism-archive.asc`. Confirm its fingerprint is **ECF3 6410 5A17 2B4B 9725 D125 7855 FB39 10C4 CA75** before using it.

On Linux, run these commands in that directory. Set `edition=offline` for the larger image.

```sh
edition=standard
iso="prism-os-1.0-refraction-rc5.2-5f1e3001-${edition}-amd64.iso"
gpg --dearmor -o prism-archive.gpg prism-archive.asc
gpgv --keyring ./prism-archive.gpg "$iso.sha256.sig" "$iso.sha256" && sha256sum -c "$iso.sha256"
```

| Edition | SHA-256 |
| --- | --- |
| Standard | `b61cb93dc4b6ff063a9cc2ba4bec30328dd02b821a6ef487120b9e0e8a27f7e1` |
| Offline | `29731aff833cff90295bdf50449fd8c75672585e3334f4e7eae67f726a73d08c` |

## Test coverage

Both images passed embedded media checks, installed on empty virtual disks and booted through the Prism OS EFI entry without the ISO. Both completed first-run setup. Offline installed Steam, GE-Proton and Steam Linux Runtime 4 without a network adapter and deferred Easy Anti-Cheat. Standard completed all three gaming setup steps after a retry during archive deployment. The hosted image files matched the signed checksums.

Testing used UEFI virtual machines with Secure Boot off. Physical hardware, disk encryption, NVIDIA hardware, Steam sign-in and gameplay remain unverified for this release.
