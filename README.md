# Prism OS by sysVoid

[MrPJRuiz/prism-os](https://github.com/MrPJRuiz/prism-os) is the official repository. Use [`stable`](https://github.com/MrPJRuiz/prism-os/tree/stable) for the current release and [`beta`](https://github.com/MrPJRuiz/prism-os/tree/beta) for ongoing development. Report bugs in [Issues](https://github.com/MrPJRuiz/prism-os/issues) and find signed downloads in [Releases](https://github.com/MrPJRuiz/prism-os/releases).

Prism OS is a Debian gaming desktop with KDE Plasma, Steam and Proton integration.

## Refraction RC6 · Stable and Beta 1704 · Flow 3

[Download Stable](https://updates.sysvoid.com/prism/stable/1704-97534b74/prism-os-rc6-stable-1704-amd64.iso) · [Download Beta](https://updates.sysvoid.com/prism/beta/1704-99acdca9/prism-os-rc6-beta-1704-amd64.iso) · [Signed checksums](https://updates.sysvoid.com/#preview)

Both images include the Still Light desktop, centered Start menu and taskbar, offline installer and first-run setup. The USB and installed system use Debian-signed Linux 7.4. Choose Install for a dedicated installer session or Try to explore Plasma 6.8.4. The clock and manual date editor follow your regional format.

The OS selector opens without an intro animation. Your default system starts after **three seconds**. Use the arrows to pause, Enter to start once or Ctrl+Enter to save a default. Choose 3, 5, 10, 15 or 30 seconds in **Settings → System → Start-up disk**. Explicit choices are preserved. Recovery keeps two previous restore points by default.

## Installation

Choose a [Stable or Beta image](https://updates.sysvoid.com/). Connect to the internet for Steam, Proton and game runtimes. Back up your data and confirm the target disk before installing.

Calamares lists integrated and dedicated graphics adapters together. Review each proposed driver. Beta uses Debian-signed Linux 7.4 for both installation and the installed system. Save the enrollment code if one appears and choose **Enroll MOK → Continue → Yes** on restart. Stable retains its existing kernel and recovery options.

On compatible hardware, configure HDR and variable refresh rate in **Settings → Display → Advanced display**. Use Automatic for full-screen games.

[RC6 build details](docs/rc6.md) · [User guide](https://www.sysvoid.com/prism-os-guide/) · [Signed updates](docs/prism-updates.md)

## Desktop and games

[Customise the lock screen](docs/lock-screen.md) in **Settings → Personalisation → Lock screen**. Move the account selector and choose which details appear. Weather stays hidden offline.

Prism OS creates desktop and Start shortcuts for detected Proton apps. To remove one,
open **Settings → Apps → Installed apps**. See the [Proton app guide](https://www.sysvoid.com/prism-os-guide/#proton-apps)
before removing an entire installation.

- US English and a US keyboard are selected first. Eastern time is the initial US zone.
- Disk encryption starts off. Select encryption during setup to protect the disk
  with a password and optionally generate a recovery key.
- Steam and 32-bit apps and GameMode start enabled under normal protection.
  This relaxes the inherited 32-bit and process tracing restrictions. Strict and
  Maximum protection keep the compatibility layer off. The Steam shortcut opens
  the client when installed or its setup page otherwise. Games can request
  GameMode with the Steam launch option `gamemoderun %command%`.
- Prism Idle estimates sunrise and sunset offline from the time zone’s reference
  city. Dawn and sunset each span 45 minutes on either side of the solar event.
  Unknown zones use 07:00 and 19:00 local time. No weather or IP lookup is used.
  Selecting another wallpaper or a slideshow disables scene switching.

## Desktop

Prism OS uses KDE Plasma as its default desktop. Before each installation,
check [KDE’s stable releases](https://download.kde.org/stable/plasma/) and
target the latest stable version. Verify compatibility with the Debian base
and document any version exceptions.

## Prism design and prototypes

- [Startup and installation notes](boot/startup.md)
- [Plymouth preview](boot/preview.html) and [GRUB prototype](boot/grub/README.md)
- [Boot and setup artwork](assets/artwork/) and [desktop wallpaper](assets/backgrounds/)

Run `node tools/test-boot.mjs` to check the standalone Plymouth simulation.
The ISO uses the city artwork in the packaged Plymouth theme and keeps the
upstream disk unlock flow. The VM image uses Debian’s signed GRUB 2.14
EFI package. The shell, KWin and overlays currently require Plasma 6.3.

Run the following from the checkout in WSL with the prismos-builder Docker image.
The Qt test takes the path to the built UI package. The namespace checker
examines paths, link targets, text and binary strings, including Qt catalogs.
It preserves copyright notices and upstream issue references.

~~~sh
python3 -B tools/test-prism-namespace.py
python3 tools/check-prism-namespace.py packages build tools boot branding assets
node tools/test-prism-start.mjs
node tools/test-prism-scenes.mjs
bash tools/test-prism-gaming.sh
bash tools/test-prism-qt.sh out/debs/prismos-ui_*.deb
~~~

Build from source with `bash build-iso.sh`. Start with fresh work and package
directories. A previous release ISO cannot be converted by renaming it.
Before packing a staged system, run
`python3 tools/check-prism-namespace.py --image /work/root /work/tree/boot`.
Use the [Plasma 6.8 profile](docs/plasma-68-port.md) for the private runtime.
