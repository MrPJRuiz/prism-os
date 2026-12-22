# Prism OS 1.0 Refraction RC5.3 · Build 1685

The four Prism Idle scenes follow the same couple from dawn to night. Look for the kitten at dawn, the resting fox by day, swallows at sunset and a shooting star at night. Choose **Time of Day** in Personalization, or [download the four 3840 × 2160 wallpapers](https://updates.sysvoid.com/prism/preview/8a35504d/Prism-Idle-4K.zip).

Both editions include Plasma 6.8.4 and First Light. Use **Settings → System → Start-up disk** to configure the graphical chooser, delay and restore options. See the [user guide](https://www.sysvoid.com/prism-os-guide/#startup).

Both Stable editions include the [customisable lock screen](lock-screen.md). Choose the account selector position and which details appear in Settings → Personalisation → Lock screen. Weather appears before sign-in when online and stays hidden offline. The desktop shortcut opens the [illustrated user guide](https://www.sysvoid.com/prism-os-guide/).

## Installation

Use an 8 GB or larger USB drive. Back up your files first. The default installation erases the selected disk. These images are for fresh installations. Changing the update channel on RC5.1 or earlier does not migrate the installation.

- [Standard · 3.57 GB](https://updates.sysvoid.com/prism/stable/5375cef5/prism-os-1.0-refraction-rc5.3-5375cef5-standard-amd64.iso) · [SHA-256](https://updates.sysvoid.com/prism/stable/5375cef5/prism-os-1.0-refraction-rc5.3-5375cef5-standard-amd64.iso.sha256) · [Signature](https://updates.sysvoid.com/prism/stable/5375cef5/prism-os-1.0-refraction-rc5.3-5375cef5-standard-amd64.iso.sha256.sig)
- [Offline · 5.51 GB](https://updates.sysvoid.com/prism/stable/5375cef5/prism-os-1.0-refraction-rc5.3-5375cef5-offline-amd64.iso) · [SHA-256](https://updates.sysvoid.com/prism/stable/5375cef5/prism-os-1.0-refraction-rc5.3-5375cef5-offline-amd64.iso.sha256) · [Signature](https://updates.sysvoid.com/prism/stable/5375cef5/prism-os-1.0-refraction-rc5.3-5375cef5-offline-amd64.iso.sha256.sig)

Standard downloads gaming components after installation. Offline includes Steam, Steam Linux Runtime 4, GE-Proton and an optional NVIDIA driver. Connect later for Easy Anti-Cheat, Steam sign-in and game downloads.

## Verification

Download the ISO, checksum, signature and [Prism archive key](https://updates.sysvoid.com/prism/prism-archive.asc) into one directory. Inspect the key with `gpg --show-keys --fingerprint prism-archive.asc`. Confirm its fingerprint is **ECF3 6410 5A17 2B4B 9725 D125 7855 FB39 10C4 CA75** before using it.

On Linux, run these commands in that directory. Set `edition=offline` for the larger image.

```sh
edition=standard
iso="prism-os-1.0-refraction-rc5.3-5375cef5-${edition}-amd64.iso"
gpg --dearmor -o prism-archive.gpg prism-archive.asc
gpgv --keyring ./prism-archive.gpg "$iso.sha256.sig" "$iso.sha256" && sha256sum -c "$iso.sha256"
```

| Edition | SHA-256 |
| --- | --- |
| Standard | `3bbbc47aef5429ccbe50a66afb297ecbbc8600f87ab5c854149d706d28e5c1f6` |
| Offline | `93a41bfeee06fa9f25a8768688c4e78af76893d02b9fd140d0eda09df9885ccc` |

## Verification results

Both images passed their embedded media checks and reached the installer in UEFI virtual machines. Offline had no network adapter. The public server copies matched the signed checksums. The development PC installed the signed package update and reported no pending upgrades.

This check stopped at the installer. It did not cover a full installation, physical USB boot or Secure Boot.
