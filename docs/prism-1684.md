# Prism OS 1.0 Refraction RC5.3 · Build 1684

The four Prism Idle scenes follow the same couple from dawn to night. Look for the kitten at dawn, the resting fox by day, swallows at sunset and a shooting star at night. Choose **Time of Day** in Personalization, or [download the four 3840 × 2160 wallpapers](https://updates.sysvoid.com/prism/preview/8a35504d/Prism-Idle-4K.zip).

Both editions include Plasma 6.8.4 and First Light. Use **Settings → System → Start-up disk** to configure the graphical chooser, delay and restore options. See the [user guide](https://www.sysvoid.com/prism-os-guide/#startup).

The [customisable lock screen](lock-screen.md) is a later development update. The downloads below contain the original build 1684 layout.

## Installation

Use an 8 GB or larger USB drive. Back up your files first. The default installation erases the selected disk. These images are for fresh installations. Changing the update channel on RC5.1 or earlier does not migrate the installation.

- [Standard · 3.57 GB](https://updates.sysvoid.com/prism/preview/8a35504d/prism-os-1.0-refraction-rc5.3-8a35504d-standard-amd64.iso) · [SHA-256](https://updates.sysvoid.com/prism/preview/8a35504d/prism-os-1.0-refraction-rc5.3-8a35504d-standard-amd64.iso.sha256) · [Signature](https://updates.sysvoid.com/prism/preview/8a35504d/prism-os-1.0-refraction-rc5.3-8a35504d-standard-amd64.iso.sha256.sig)
- [Offline · 5.50 GB](https://updates.sysvoid.com/prism/preview/8a35504d/prism-os-1.0-refraction-rc5.3-8a35504d-offline-amd64.iso) · [SHA-256](https://updates.sysvoid.com/prism/preview/8a35504d/prism-os-1.0-refraction-rc5.3-8a35504d-offline-amd64.iso.sha256) · [Signature](https://updates.sysvoid.com/prism/preview/8a35504d/prism-os-1.0-refraction-rc5.3-8a35504d-offline-amd64.iso.sha256.sig)

Standard downloads gaming components after installation. Offline includes Steam, Steam Linux Runtime 4, GE-Proton and an optional NVIDIA driver. Connect later for Easy Anti-Cheat, Steam sign-in and game downloads.

## Verification

Download the ISO, checksum, signature and [Prism archive key](https://updates.sysvoid.com/prism/prism-archive.asc) into one directory. Inspect the key with `gpg --show-keys --fingerprint prism-archive.asc`. Confirm its fingerprint is **ECF3 6410 5A17 2B4B 9725 D125 7855 FB39 10C4 CA75** before using it.

On Linux, run these commands in that directory. Set `edition=offline` for the larger image.

```sh
edition=standard
iso="prism-os-1.0-refraction-rc5.3-8a35504d-${edition}-amd64.iso"
gpg --dearmor -o prism-archive.gpg prism-archive.asc
gpgv --keyring ./prism-archive.gpg "$iso.sha256.sig" "$iso.sha256" && sha256sum -c "$iso.sha256"
```

| Edition | SHA-256 |
| --- | --- |
| Standard | `a9a369c238858ab9ce1f4119f245386bd8e24886dacf728bb5d94ccd625588fb` |
| Offline | `30438a56601ed9f90bcf4ae4f67f0ff691f4ce9686b66b108ed7a543eb4b1e0d` |

## Test coverage

Both signed images passed embedded media checks and reached the Plasma desktop in UEFI virtual machines. Offline ran without a network adapter. Both showed the new Night scene. All 15 packaged wallpaper files matched the installed VM and development PC. The installed VM also displayed the updated sign-in screen.

This refresh did not include a full fresh installation, Secure Boot testing or physical installation from USB. The signed package channels and recovery image have separate release schedules.
