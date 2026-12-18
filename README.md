# sysVoid OS

**A Debian desktop that follows your day.** sysVoid OS is a fork of [WildOS](https://github.com/wildorigins/wildos) built on Debian 13 and KDE Plasma 6. It brings a familiar Start menu, local accounts and optional Windows virtualization to a desktop with its own skyline, colors and characters.

[Explore sysVoid OS](https://www.sysvoid.com/sysvoid-os/) · [Quick guide](https://www.sysvoid.com/guide/) · [What's changed](CHANGELOG.md) · [License](LICENSE)

![sysVoid OS desktop at night](docs/sysvoid/night.webp)

## What's in the preview

- **Five skies, one desktop.** Choose automatic backgrounds in Settings → Personalisation → Background. The 4K artwork and system accent follow dawn, day, full sun, sunset and night. You can also keep a single scene. Sign-in follows local time without requesting weather or location.
- **Ten account pictures.** Choose a character while creating your account. Change it later under Settings → Accounts → Your info, or choose your own photo.
- **A familiar workspace.** Search from Start, pin apps, browse Files and use the Store. The taskbar can be centered or left-aligned.
- **Windows Mode.** The optional setup downloads Windows 11 from Microsoft and runs it in a separate virtual machine. It requires compatible hardware and a Windows license. Check the apps and games you rely on before switching. GPU access and anti-cheat support vary.
- **Updates and recovery.** Settings checks the configured package sources. Signed sysVoid packages preserve customized components as upstream changes are reviewed. Create a restore point or roll back system changes under System → Recovery. Keep a separate backup of your files.

| Sign-in at sunset | Choose a character |
| --- | --- |
| ![Time-aware login](docs/sysvoid/login-sunset.webp) | ![The ten account pictures in setup](docs/sysvoid/picker.webp) |
| **Updates** | **Recovery** |
| ![Updates in Settings](docs/sysvoid/updates.webp) | ![Restore points and reset options](docs/sysvoid/recovery.webp) |

## Try the source build

This is a development preview. The screenshots show installed QEMU test systems, including changes newer than the last packaged ISO. No public installer is attached to this preview. The previous sysVoid distribution has a different base. Use a fresh virtual disk when testing this version.

On an x86-64 Linux build host with Bash, Git and Docker, clone the full repository so the build can read its history. The ISO builder uses a privileged container. Review the scripts and use a dedicated build environment.

```sh
git clone https://github.com/MrPJRuiz/sysVoid-OS-wildos.git
cd sysVoid-OS-wildos
./build-iso.sh
```

Look in `out/` for the ISO. Use `./build-iso.sh --incremental` for subsequent local builds. Boot the ISO in an x86-64 UEFI VM, select the virtual disk, then eject the ISO before restarting. We tested the installer with eight virtual CPUs, 16 GiB of memory and a sparse 180 GiB disk. These are test settings, not minimum requirements.

## Development

| Area | Source |
| --- | --- |
| ISO builder and installer | [build](build/) and [installer](packages/wildos-installer/) |
| Sign-in, boot animation and account art | [branding](packages/wildos-branding/) |
| Daylight schedule and palettes | [Daylight.qml](packages/wildos-ui/qml/Daylight.qml) |
| First boot and preferences | [Welcome](packages/wildos-welcome/) and [Settings](packages/wildos-settings/) |
| Windows integration | [Windows Mode](packages/wildos-winmode/) |
| System recovery | [Recovery](packages/wildos-recovery/) |
| Package channels and staging | [Maintainer guide](tools/sysvoid/) |

The existing `wildos-*` package names and module identifiers keep upstream integrations compatible. The project retains the upstream license and attribution. Changes to the source repository do not automatically publish packages to installed systems.

[Contact sysVoid](https://www.sysvoid.com/contact/) · [Security reporting](SECURITY.md)
