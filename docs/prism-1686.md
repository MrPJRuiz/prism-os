# Prism OS 1.0 Refraction RC5.3 · Build 1686

First Light plays once before **Choose what to start**. Use the arrow keys and Enter to select Prism OS, another detected system or recovery. After you choose Prism OS, the selector stays visible while the desktop loads. New installations use a three-second countdown. Existing PCs keep their preferences under **Settings → System → Start-up disk**.

Recovery now defaults to the two newest system restore points. Shared GRUB commands reduce TPM event log usage. On the development PC, the log dropped from 64,900 to 56,385 bytes and both EFI measurements returned with Secure Boot enabled.

[User guide](https://www.sysvoid.com/prism-os-guide/) · [Boot test results](https://github.com/MrPJRuiz/prism-os/blob/15465c88/docs/beta-boot.md)

Use an 8 GB or larger USB drive. Back up your files before installing. The default installation erases the selected disk. RC5.1 and earlier require a fresh installation.

Standard downloads gaming components after installation. Offline bundles Steam, Steam Linux Runtime 4, GE-Proton and optional NVIDIA drivers. Both editions install without a network connection.

## Stable downloads

Stable is the default for everyday use.

- [Standard · 3.57 GB](https://updates.sysvoid.com/prism/stable/15465c88/prism-os-1.0-refraction-rc5.3-15465c88-standard-amd64.iso) · [SHA-256](https://updates.sysvoid.com/prism/stable/15465c88/prism-os-1.0-refraction-rc5.3-15465c88-standard-amd64.iso.sha256) · [Signature](https://updates.sysvoid.com/prism/stable/15465c88/prism-os-1.0-refraction-rc5.3-15465c88-standard-amd64.iso.sha256.sig)
- [Offline · 5.51 GB](https://updates.sysvoid.com/prism/stable/15465c88/prism-os-1.0-refraction-rc5.3-15465c88-offline-amd64.iso) · [SHA-256](https://updates.sysvoid.com/prism/stable/15465c88/prism-os-1.0-refraction-rc5.3-15465c88-offline-amd64.iso.sha256) · [Signature](https://updates.sysvoid.com/prism/stable/15465c88/prism-os-1.0-refraction-rc5.3-15465c88-offline-amd64.iso.sha256.sig)

## Beta downloads

Beta follows the testing channel and receives future changes before Stable.

- [Standard · 3.57 GB](https://updates.sysvoid.com/prism/beta/15465c88/prism-os-1.0-refraction-rc5.3-beta-15465c88-standard-amd64.iso) · [SHA-256](https://updates.sysvoid.com/prism/beta/15465c88/prism-os-1.0-refraction-rc5.3-beta-15465c88-standard-amd64.iso.sha256) · [Signature](https://updates.sysvoid.com/prism/beta/15465c88/prism-os-1.0-refraction-rc5.3-beta-15465c88-standard-amd64.iso.sha256.sig)
- [Offline · 5.51 GB](https://updates.sysvoid.com/prism/beta/15465c88/prism-os-1.0-refraction-rc5.3-beta-15465c88-offline-amd64.iso) · [SHA-256](https://updates.sysvoid.com/prism/beta/15465c88/prism-os-1.0-refraction-rc5.3-beta-15465c88-offline-amd64.iso.sha256) · [Signature](https://updates.sysvoid.com/prism/beta/15465c88/prism-os-1.0-refraction-rc5.3-beta-15465c88-offline-amd64.iso.sha256.sig)

## Verification

All four images passed their media checks and booted to the installer in UEFI virtual machines. Both Offline images reached the installer without a network adapter. These tests stopped before disk installation.

Download the ISO, checksum, signature and [Prism archive key](https://updates.sysvoid.com/prism/prism-archive.asc) into one directory. Inspect the key with `gpg --show-keys --fingerprint prism-archive.asc`. Confirm its fingerprint is **ECF3 6410 5A17 2B4B 9725 D125 7855 FB39 10C4 CA75** before using it.

On Linux, run these commands in that directory. Set `edition=offline` for the larger image.

```sh
edition=standard
iso="prism-os-1.0-refraction-rc5.3-15465c88-${edition}-amd64.iso"
gpg --dearmor -o prism-archive.gpg prism-archive.asc
gpgv --keyring ./prism-archive.gpg "$iso.sha256.sig" "$iso.sha256" && sha256sum -c "$iso.sha256"
```

For Beta, use `rc5.3-beta-15465c88` in place of `rc5.3-15465c88` in the filename.

| Channel | Edition | SHA-256 |
| --- | --- | --- |
| Stable | Standard | `3ed4ed227658f8ce3451f096cafa9feb4ff4873f4df5e0dc54caf3bea8313357` |
| Stable | Offline | `20e6ff457f4130192f793bffbabd21b562d4a3097b08d38af4be2955bc3952e0` |
| Beta | Standard | `8aee3d84b84a779c1c2d71bb7a9b6cf26a96ab3e1cfce10565169c5f77ddfdef` |
| Beta | Offline | `7225f9b7e841a3face9808655b4fa1421d0f405939c9ea35eb3eeb9f528b1ab7` |
