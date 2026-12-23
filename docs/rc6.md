# Refraction RC6

## Beta 1691

The Beta image uses one native Plasma 6.8.4 session and Qt 6.11.2.
Setup remembers account details when you go back and displays the Secure
Boot code with numbered instructions when enrollment is pending. Store
uses the matching Qt and AppStream libraries. Desktop menus open at the
pointer and move inward at screen edges.

Existing RC6 Beta users can [review the offline upgrade](../build/prism-next/native/release/README.md)
before scheduling it. Chromium, Prism Capture and Task Manager remain
available when Brave, Spectacle and Plasma System Monitor are removed.

## Stable 1690

One amd64 download per channel. USB startup and recovery use the signed
Debian 7.3.4 kernel. The installer adds Linux 7.4 with matching module
headers. Secure Boot users can authorize both the kernel and a supported
NVIDIA driver in one enrollment. Keep the signed fallback.

| Component | Build |
| --- | --- |
| Debian / systemd | 13.8 / 263 |
| Plasma and KWin / Frameworks / Qt | 6.8.4 / 6.33 / 6.12.1 |
| Wayland / Mesa / Vulkan loader | 1.26.0 / 26.3.3 / 1.4.372.0 |
| NVIDIA for supported cards | 620.85.02 |
| PipeWire / BlueZ | 1.6.12 / 5.88 |
| Calamares / GRUB / mokutil | 3.4.3 / 2.14 / 0.7.3 |
| SQLite | 3.55.0 |
| Python system / optional interpreter | 3.13.5 / 3.15.3 |
| Brave / Chromium | 1.101.67 / 156.0.8078.159 |

The general kernel enables dynamic preemption, multi-generation LRU,
Intel and AMD P-state drivers, compressed memory support and DRM modules
for AMD, i915 and Xe. Hardware determines which drivers load. The Intel
HWP service checks AC power and active driver support. Keep the I²C and
certificate fixes until the [firmware tests](beta-firmware.md) pass without them.

Both Python interpreters share SQLite 3.55.0. Keep the system interpreter
for python3-apt and Debian extensions. Replacing the system symlink leaves
compiled modules unavailable to APT. Steam and Proton use network setup.
The image omits the extra development kernel, GCC 16 toolchain and game
archives. Driver setup retains its signed local package repository.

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

## Release verification

The [Stable and Beta images](https://updates.sysvoid.com/) use source revision
`e5baa442`. Both include the Quick Settings repair, updated power menu,
gaming setup restart fix and notification buttons for app actions and system settings.
Both passed the media check and booted to the installer in offline Secure Boot VMs.

In Settings → System → Start-up disk, choose 3, 5, 10, 15 or
30 seconds. New installations use 3 seconds. Existing preferences persist.

![Prism OS startup selector](https://www.sysvoid.com/wp-content/uploads/prism-os/rc6/selector-rc6.jpg)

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
