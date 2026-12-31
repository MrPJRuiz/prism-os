# Refraction RC6

## Stable and Beta 1704 · Flow 3

Still Light is available through Settings → Updates. Install build 1704 and restart. Open Prism OS Update, review the desktop package changes and schedule the offline restart. Back up bookmarks before accepting any app replacements on older desktops. Existing personal preferences can override new defaults. Both 1704 ISOs include the Still Light taskbar and Start menu.

Beta 1702 checks graphics asynchronously and lets you retry. When the live kernel and firmware disagree about Secure Boot, setup still prepares signing and enrollment. The [EFI visibility tool](../build/iso/beta/README.md#optional-fallback-visibility) is optional and does not run automatically.

Build 1701 unlocks KDE Wallet at first sign-in, waits for the desktop before gaming setup, and protects the previous boot image during updates.

Each image uses one native Plasma 6.8.4 session and Qt 6.11.2.
Setup remembers account details when you go back and displays the Secure
Boot code with numbered instructions when enrollment is pending. Store
uses the matching Qt and AppStream libraries. Desktop menus open at the
pointer and move inward at screen edges.

Existing RC6 users can install build 1704 on either channel in Settings → Updates, then restart
and choose Review if offered. Review any requested changes before scheduling the desktop upgrade. Open **Prism OS Update** from Start to return later.
Check the [offline upgrade instructions](https://updates.sysvoid.com/#flow3-update)
before scheduling it. Back up your files and bookmarks. On older desktops,
Chromium, Prism Capture and Task Manager replace Brave, Spectacle and
Plasma System Monitor.

## Software in the images

Both 1704 images use Debian-signed 7.4-amd64 on the USB and installed system. Enroll the driver key only when prompted. Existing systems keep their current kernels.

| Component | Build |
| --- | --- |
| Debian / systemd | 13.8 / 263 |
| Plasma and KWin / Frameworks / Qt | 6.8.4 / 6.32.0 / 6.11.2 |
| Wayland / Mesa / Vulkan loader | 1.26.0 / 26.3.3 / 1.4.372.0 |
| NVIDIA for supported cards | 620.85.02 |
| PipeWire / BlueZ | 1.6.12 / 5.88 |
| Calamares / UEFI GRUB / mokutil | 3.4.3 / 2.12-9+deb13u4 / 0.7.3 |
| BIOS USB GRUB / shim and MokManager | 2.16 / 16.1 |
| Plymouth / dracut | 26.134.222 / 113 |
| LibreOffice / OpenSSH | 26.8.4.1 / 10.6p2 |
| SQLite | 3.55.0 |
| Python system / optional interpreter | 3.14.11 / 3.15.3 |
| Chromium | 156.0.8078.159 |

The general kernel enables dynamic preemption, multi-generation LRU,
Intel and AMD P-state drivers, compressed memory support and DRM modules
for AMD, i915 and Xe. Hardware determines which drivers load. The Intel
HWP service checks AC power and active driver support. Keep the I²C and
certificate fixes until the [firmware tests](beta-firmware.md) pass without them.

The USB includes GE-Proton 11-20 and Steam Linux Runtime 4. Sign in to Steam online to download games and Valve Proton.
The USB carries the prebuilt NVIDIA packages for supported GPUs. Cooler
and standalone RDP are optional packages on the media.

## Upstream review through 9948a104

Selected changes from the 30 incoming commits

- 8287d548 bounds USB keyboard queries during startup.
- 3ee5c1cf retries Bluetooth battery discovery.
- 8abf9ff4 lets KWin choose effects with software rendering.
- 00ace2ea, 6e861316, aab90a4a and b3b10614 repair touchpad, wheel,
  middle-click and widget editing behavior. The private KWin build also
  adapts the outline and Windows border effects to the 6.8 rendering API.

Keep Prism's lock screen and weather implementation. Changes involving
passwordless login, clipboard sharing, network policy and snapshot exclusions
need separate review. The Flatpak startup fix needs a tested Debian rebuild.
No blanket merge or history rewrite was performed.

## Verification

Download the ISO, checksum and checksum signature for the same channel from
[sysVoid](https://updates.sysvoid.com/#preview). Put all three in one directory.
With the Prism archive key already trusted, run these commands for Stable.
For Beta, set `image=prism-os-rc6-beta-1704-amd64.iso` instead.

~~~sh
image=prism-os-rc6-stable-1704-amd64.iso
gpg --verify "$image.sha256.sig" "$image.sha256" && sha256sum -c "$image.sha256"
~~~

Confirm the signing fingerprint matches `ECF3 6410 5A17 2B4B 9725 D125 7855 FB39 10C4 CA75`.
The [public key](https://updates.sysvoid.com/prism/prism-archive.asc) is available
for first-time verification. Check its fingerprint before importing it.
Stop if either check fails.

## Installation and first boot

Use an 8 GB or larger USB drive. Writing the image erases that drive.
Select the image and confirm the USB drive in Rufus or balenaEtcher.
Start the write without changing formatting settings. If Rufus says it
will use DD Image mode, click **OK**. If offered a choice, select **DD
Image mode**. A direct write preserves Prism's GPT,
EFI boot partition and media check. No manual formatting is needed.
Boot in UEFI mode. Install opens a dedicated session and Try opens Plasma.
Back up the destination disk before selecting an erase option.

If prompted, record the eight-digit code before restarting. Start from the
installed disk, press a key at the blue prompt, then choose Enroll MOK →
Continue → Yes. Enter the code and select Reboot. Confirm the region and
time zone during setup. Check the running kernel with `uname -r`.

In Settings → Time and language → Date and time, turn off automatic time
to set an offline clock. Follow the example for the selected region.
December 23 appears as 12/23/2026 in US English and 23/12/2026 in UK English.
The time zone controls the local hour independently of the date format.

In Settings → System → Start-up disk, choose 3, 5, 10, 15 or
30 seconds. New installations use 3 seconds. Existing preferences persist.

![Prism OS startup selector](https://www.sysvoid.com/wp-content/uploads/prism-os/rc6/selector-rc6.jpg)

## Build 1704 verification

Both channel indexes had the same Packages digest. All 69 public package
downloads matched the signed index. Both ISO downloads matched the local
signed checksums. The media checks covered the reset manifest, EFI loader,
kernel, offline driver files, installed package revisions and channel selection.

| Image | SHA-256 |
| --- | --- |
| Stable | `97534b74b96dc53b1d35db41fdbf92fd510cb4281f93b93033bffde68edf128a` |
| Beta | `99acdca9549e5399e6ca54346b28dd30ee321287012682e97a34d5d0ec490118` |

The Settings upgrade tests covered Stable 1701 and Beta 1702 to 1704.
Both native desktop reviews listed seven upgrades and zero removals.
After restart, Settings, branding and shell reported r1704. The Stable
test retained the original Prism kernel and Secure Boot enrollment.

KVM tests used OVMF Secure Boot and virtio graphics. Each ISO installed
first on a blank disk with no network adapter, then on a separate disk
with a connected adapter. Both connected installer captures contained
zero packets. All four desktops reported Secure Boot enabled, build 1704
and no failed system units. Steam was present on each desktop. The tests
do not cover a physical NVIDIA card, firmware
enrollment on a new PC or real game launches.

### Original RC6 verification (822b1967)

Networked UEFI VM tests covered installation, the signed fallback, MOK
enrollment, first setup, the desktop and application launches. A second
installation checked the corrected selector and virtio driver detection.
Stable media booted to the Graphics step with Secure Boot enabled.

The development PC booted its hardware test kernel with Secure Boot and
integrity lockdown. The selector waited 3.000 seconds. Both Settings
runtimes loaded 102 native pages each. Eleven applications passed short
launch checks. Both Vulkan loaders created queues on the RTX 3090.
These checks cover startup and page loading. They do not validate every
configuration change, optional KDE module or physical GPU combination.

## Beta 1702 verification

A clean QEMU/KVM install from emulated USB to NVMe with OVMF Secure Boot
completed offline. The disconnected installer capture contained no packets.
After MokManager enrollment, first-run setup reached Plasma on
`7.4.0-prism-beta4`. Secure Boot was enabled and both system and user
sessions reported zero failed units. This VM used virtio graphics.
Physical NVIDIA hardware and motherboard-specific boot menus remain unverified.

Settings upgraded the 1701 test root to 1702 using the staged Beta repository.
One package changed and none were removed. Existing users can restart normally.
The optional EFI visibility change requires a separate manual review.

## Build 1701 verification

Both USB images completed offline NVMe installs in Secure Boot VMs.
The installer network captures contained no packets. After enrollment,
both machines ran Prism 7.4.0-prism-beta4 with Secure Boot enabled.
The default Secrets collection unlocked on first login, GE-Proton 11-20
was present and system and user service checks showed zero failed units.
Both installed desktops powered off normally.

The live installer no longer starts the display manager during shutdown.
One Beta live session still took about 95 seconds to power off after a
completed installation. Allow shutdown to finish before removing power.
These tests used virtual graphics and did not exercise physical Broadcom,
NVIDIA or laptop lid hardware.

On separate copies of build 1700, Settings installed the signed 1701
update from each staged channel and prompted for restart. The native
review on both listed 11 upgrades and no removals. Applying those plans
in isolated test roots verified all 2,130 packages and preserved KDE PAM
files. This test did not exercise the Btrfs snapshot or offline reboot.
Older desktop migrations still require explicit review.

## Build 1700 verification

Both USB images installed offline in isolated UEFI virtual machines with
Secure Boot enabled. After enrollment, each booted Prism 7.4.0-prism-beta4
and completed desktop setup. The optional speech voice download recovered
when networking returned.

Settings installed 1700 from signed staging repositories on test copies of
Stable 1691 and Beta 1695. Each requested a restart. The separate desktop
transaction planned no removals on those two systems. Older desktop
migrations may remove applications and require explicit review.

Fast Startup checks used simulated disk states. Physical Windows dual boot
and NVIDIA hardware were outside the VM tests.
