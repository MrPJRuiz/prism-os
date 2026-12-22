# Prism OS by sysVoid

[MrPJRuiz/prism-os](https://github.com/MrPJRuiz/prism-os) is the official repository. Use [`stable`](https://github.com/MrPJRuiz/prism-os/tree/stable) for the current release and [`beta`](https://github.com/MrPJRuiz/prism-os/tree/beta) for ongoing development. Report bugs in [Issues](https://github.com/MrPJRuiz/prism-os/issues) and find signed downloads in [Releases](https://github.com/MrPJRuiz/prism-os/releases).

Prism OS is a gaming-focused Debian distribution in development based on
[Wild OS](https://github.com/wildorigins/wildos). The initial import uses
[upstream revision 5d3dc4fd](https://github.com/wildorigins/wildos/commit/5d3dc4fd400b26529679329947eb461f53411baf).

## Boot and recovery · Build 1686

On new installations, First Light plays once, then **Choose what to start** shows Prism OS, detected systems such as Windows, and available recovery options. Press an arrow to stop the timer and choose a tile. Press Enter to start immediately. Without input, the default starts after a short countdown.

Existing installations keep their preferences. In **Settings → System → Start-up disk**, select the every-start option and a three-second wait to match the Beta test PC. Encrypted disks still prompt for unlock.

The default is two system restore points. See [boot and recovery test results](docs/beta-boot.md).

## Stable · Refraction RC5.3 · build 1686

First Light now runs before the graphical start-up manager. Choose the default system, timer and restore options in **Settings → System → Start-up disk**. This build also fixes password checks for automatic starts of another system and retries a missed Wayland console switch after sign-in.

[Start-up manager guide](https://www.sysvoid.com/prism-os-guide/#startup) · [Development notes](https://updates.sysvoid.com/#whats-new) · [RC5.2.1 trial migration](migration/README.md)

## Customise the lock screen

[Customise the lock screen](docs/lock-screen.md) in **Settings → Personalisation → Lock screen**. Move the floating account selector, choose which details appear and control weather before sign-in. Weather stays hidden offline. See the [WordPress user guide](https://www.sysvoid.com/prism-os-guide/#lock-screen) for setup and location privacy.

## Download Stable or Beta

[Explore the desktop](https://www.sysvoid.com/prism-os/) · [Stable downloads](https://updates.sysvoid.com/#preview) · [Beta downloads](https://updates.sysvoid.com/#beta-downloads) · [User guide](https://www.sysvoid.com/prism-os-guide/) · [RC5.3 release notes](docs/prism-1686.md) · [Chromium and guide VM tests](docs/prism-1676.md) · [First-install gaming setup](docs/prism-1675.md) · [Keyboard and font VM tests](docs/prism-1674.md) · [Settings and Task View VM tests](docs/prism-1673.md) · [Boot verification](docs/prism-boot-1671.md) · [Wallpaper tests](docs/prism-idle-1670.md)

![Prism Idle at dawn, day, sunset and night](docs/prism/rc53/Prism-Idle.jpg)

[Download all four 4K wallpapers](https://sysvoid.com/updates/prism/preview/8a35504d/Prism-Idle-4K.zip) or choose **Time of Day** in Personalization.

The [Plasma Next profile](docs/plasma-68-port.md) runs Plasma and KWin 6.8.4,
KDE Frameworks 6.33 and Qt 6.12.1 in a private runtime on Debian 13.
GRUB 2.14 starts the live installer. In Time of Day mode, Prism Idle follows the sun across four 4K scenes on the desktop, lock screen and sign-in screen.

**Fresh install required.** Moving from RC5.1 or earlier? Back up your files and install from USB. RC5.2 uses new package names and a separate update archive. Switching channels on an older installation won’t upgrade it to RC5.3.
[Prism package updates](docs/prism-updates.md) use the signed Prism OS archive.
Debian security fixes stay enabled. For fresh installations, use the RC5.3 Standard or Offline ISO.

## Fresh installations

Choose **Standard** for a smaller download or **Offline** to set up Steam and
Prism OS Proton without a connection. Steam sign-in, updates and some runtimes
still require internet. Back up your files before installing.

RC5.2 creates desktop and Start shortcuts for detected Proton apps. To remove one,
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
