# Prism OS 1.0 Refraction RC5.1

Build **1680** · AMD64 · ISO identifier `9e21296c` · Build commit `c123378e` · Release candidate for fresh-install testing

| Edition | Download | Verification |
| --- | --- | --- |
| Standard | [3.33 GB ISO](https://sysvoid.com/updates/prism/preview/9e21296c/prism-os-1.0-refraction-rc5.1-9e21296c-standard-amd64.iso) | [SHA-256](https://sysvoid.com/updates/prism/preview/9e21296c/prism-os-1.0-refraction-rc5.1-9e21296c-standard-amd64.iso.sha256) · [Signature](https://sysvoid.com/updates/prism/preview/9e21296c/prism-os-1.0-refraction-rc5.1-9e21296c-standard-amd64.iso.sha256.sig) |
| Offline | [5.26 GB ISO](https://sysvoid.com/updates/prism/preview/9e21296c/prism-os-1.0-refraction-rc5.1-9e21296c-offline-amd64.iso) | [SHA-256](https://sysvoid.com/updates/prism/preview/9e21296c/prism-os-1.0-refraction-rc5.1-9e21296c-offline-amd64.iso.sha256) · [Signature](https://sysvoid.com/updates/prism/preview/9e21296c/prism-os-1.0-refraction-rc5.1-9e21296c-offline-amd64.iso.sha256.sig) |

Both editions install Prism OS without internet. Standard downloads gaming components during setup. Offline includes Steam, Steam Linux Runtime 4, GE-Proton, 32-bit libraries and an optional NVIDIA driver for supported hardware. Connect for Steam sign-in, client updates, missing runtimes and game downloads.

Back up your files before installing. Flash the ISO with Etcher to an 8 GB or larger USB drive. Check the USB target in Etcher and the installation disk in Prism. The default install erases the selected disk.

## What changed since RC5

- Choose **Time of Day** during setup or in Personalization for four Prism Idle scenes with matching accents. You can also pick a fixed scene for the desktop or lock screen.
- Light and Automatic improve contrast in Settings and the taskbar. Chromium shows Minimize, Maximize and Close by default.
- Click the Steam tray icon for your Library. Right-click for quick actions. Offline now includes Steam Linux Runtime 4.
- Security checks run ten minutes after startup and every four hours. Settings shows the next check. This release also fixes Start search, the widget editor and Weather Report.

Existing RC5 users can back up their files and choose **Beta** in Settings → Updates to get build 1680 without reinstalling.

## Verification

Verify the checksum signature with the [Prism archive key](https://updates.sysvoid.com/prism/prism-archive.asc), then compare the ISO with the signed SHA-256 checksum.

- standard · `2c4529d9830da985715bafff5a523d848d2a2373775a4a92caa4a2cced90f6e7`
- offline · `59c93d69ba387405c34c0036c10ca45cef1a5f2d2b09f6cd009d9d7c467ade96`

Both images passed their embedded media checks and booted to the installer in UEFI virtual machines. The Offline VM had no network adapter. The hosted files matched the local checksums. Physical hardware and full installations remain untested for this build.
