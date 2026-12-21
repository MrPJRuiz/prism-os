# Prism Idle verification for build 1670

Both amd64 preview images passed the media integrity check, reset manifest
verification and SHA-256 comparison. The staged system passed dpkg --audit,
apt-get check and a simulated upgrade.

![Four desktop captures from the Standard VM](prism/idle-1670.jpg)

## Live desktop

In QEMU/KVM with networking disabled and America/New_York as the system zone,
we changed the guest clock and waited for the normal wallpaper timer. We used
the ISO kernel and initrd with a temporary serial debug console for the clock
tests. The published boot menu does not enable that console.

| Edition | Simulated local date | Observed scene changes |
| --- | --- | --- |
| Standard | June 21, 2026 | Night at 03:00, dawn at 05:25, day at 06:30, sunset at 20:30, night at 22:00 |
| Offline | December 21, 2026 | Sunset in the late afternoon, night after the clock moved to 18:00 |

On Standard, the same Plasma process stayed up throughout the cycle. Screen
samples during each transition showed a gradual change. Allow up to a minute
after a clock change. Offline also booted through the UEFI Try Prism OS menu.

## Scope

These tests cover live sessions. They do not certify disk installation or
physical graphics hardware. The simulated June date triggered a slow-clock
warning. Both live guests logged a systemd-sysctl error applying ptrace_scope
1 while the active value was already 3. The solar service completed successfully.
