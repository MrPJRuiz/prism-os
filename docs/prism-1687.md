# Prism OS 1.0 Refraction RC5.3 · Build 1687

**Choose what to start** opens without an intro animation. Leave the keyboard alone and the default system starts after five seconds on a fresh installation. Press an arrow to pause, Enter to boot once or Ctrl+Enter to save a default. Existing installations keep their saved delay. Change it in **Settings → System → Start-up disk**. Recovery retains two system restore points by default.

![Prism OS selector with five seconds left](https://updates.sysvoid.com/prism/preview/c52cf9c8/countdown.webp)

Calamares 3.4.3 powers the installer on Debian 13.8. Prism’s translated disk choices preserve MB, GB and TB labels. System applications including Mail use SQLite 3.55.0. The release integrates 87 upstream changes covering network profiles, audio CDs in Files, driver enrollment, controller support, translations, Windows Mode and office apps.

**HDR and variable refresh rate (VRR)** are available on compatible displays in **Settings → Display → Advanced display**. Choose Automatic for VRR in full-screen games. Support depends on the GPU, driver, connection and monitor.

Both channels ship Debian’s signed Linux 7.3.4. Linux 7.4 testing used a locally signed development kernel. On compatible Intel PCs running 7.4 or newer, the system can enable HWP dynamic boost on AC power.

[Software versions](https://www.sysvoid.com/prism-os/#versions) · [User guide](https://www.sysvoid.com/prism-os-guide/) · [Boot test results](https://github.com/MrPJRuiz/prism-os/blob/c52cf9c8/docs/beta-boot.md)

[View a one-time boot choice](https://updates.sysvoid.com/prism/preview/c52cf9c8/choose.webp) · [Installer screenshot](https://updates.sysvoid.com/prism/preview/c52cf9c8/installer.webp)

Use an 8 GB or larger USB drive. Back up your files before installing. The default installation erases the selected disk. RC5.1 and earlier require a fresh installation.

Standard downloads gaming components after installation. Offline bundles Steam, Steam Linux Runtime 4, GE-Proton and optional NVIDIA drivers. Both editions install without a network connection.

## Stable downloads

Stable is the default for everyday use.

- [Standard · 3.59 GB](https://updates.sysvoid.com/prism/stable/c52cf9c8/prism-os-1.0-refraction-rc5.3-c52cf9c8-standard-amd64.iso) · [SHA-256](https://updates.sysvoid.com/prism/stable/c52cf9c8/prism-os-1.0-refraction-rc5.3-c52cf9c8-standard-amd64.iso.sha256) · [Signature](https://updates.sysvoid.com/prism/stable/c52cf9c8/prism-os-1.0-refraction-rc5.3-c52cf9c8-standard-amd64.iso.sha256.sig)
- [Offline · 5.52 GB](https://updates.sysvoid.com/prism/stable/c52cf9c8/prism-os-1.0-refraction-rc5.3-c52cf9c8-offline-amd64.iso) · [SHA-256](https://updates.sysvoid.com/prism/stable/c52cf9c8/prism-os-1.0-refraction-rc5.3-c52cf9c8-offline-amd64.iso.sha256) · [Signature](https://updates.sysvoid.com/prism/stable/c52cf9c8/prism-os-1.0-refraction-rc5.3-c52cf9c8-offline-amd64.iso.sha256.sig)

## Beta downloads

Beta follows the testing channel and receives future changes before Stable.

- [Standard · 3.59 GB](https://updates.sysvoid.com/prism/beta/c52cf9c8/prism-os-1.0-refraction-rc5.3-beta-c52cf9c8-standard-amd64.iso) · [SHA-256](https://updates.sysvoid.com/prism/beta/c52cf9c8/prism-os-1.0-refraction-rc5.3-beta-c52cf9c8-standard-amd64.iso.sha256) · [Signature](https://updates.sysvoid.com/prism/beta/c52cf9c8/prism-os-1.0-refraction-rc5.3-beta-c52cf9c8-standard-amd64.iso.sha256.sig)
- [Offline · 5.52 GB](https://updates.sysvoid.com/prism/beta/c52cf9c8/prism-os-1.0-refraction-rc5.3-beta-c52cf9c8-offline-amd64.iso) · [SHA-256](https://updates.sysvoid.com/prism/beta/c52cf9c8/prism-os-1.0-refraction-rc5.3-beta-c52cf9c8-offline-amd64.iso.sha256) · [Signature](https://updates.sysvoid.com/prism/beta/c52cf9c8/prism-os-1.0-refraction-rc5.3-beta-c52cf9c8-offline-amd64.iso.sha256.sig)

## Verification

All four images passed their media checks and booted to the installer in UEFI virtual machines. Both Offline images reached the installer without a network adapter. These tests stopped before disk installation.

Download the ISO, checksum, signature and [Prism archive key](https://updates.sysvoid.com/prism/prism-archive.asc) into one directory. Inspect the key with `gpg --show-keys --fingerprint prism-archive.asc`. Confirm its fingerprint is **ECF3 6410 5A17 2B4B 9725 D125 7855 FB39 10C4 CA75** before using it.

On Linux, run these commands in that directory. Set `edition=offline` for the larger image.

```sh
edition=standard
iso="prism-os-1.0-refraction-rc5.3-c52cf9c8-${edition}-amd64.iso"
gpg --dearmor -o prism-archive.gpg prism-archive.asc
gpgv --keyring ./prism-archive.gpg "$iso.sha256.sig" "$iso.sha256" && sha256sum -c "$iso.sha256"
```

For Beta, use `rc5.3-beta-c52cf9c8` in place of `rc5.3-c52cf9c8` in the filename.

| Channel | Edition | SHA-256 |
| --- | --- | --- |
| Stable | Standard | `0cbb63f45a96d33e9b8586232872af8b7aa2d169f8e8ffff0538b0c90d93ddf8` |
| Stable | Offline | `c3953452b1d38d58ca5e758bce43da10b1206bb4aa23087033c0262f9bfdf693` |
| Beta | Standard | `daf9a4dede656daf711cb68a569110366923be0dc93a15e9363f4a3d055f0ca8` |
| Beta | Offline | `2e297ee77d6beb4aff7fb5429b16ca7d7d97ffbe90081ceaf323bff9d63ec95a` |
