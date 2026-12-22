# Beta boot selector · December 22, 2026

Normal starts go directly to **Choose what to start** after firmware, hidden GRUB and early hardware initialization. There is no opening animation. The selector uses the PC's available systems and recovery options. The background is static. The countdown at the bottom names the default system.

Under **Settings → System → Start-up disk**, choose the default system and select a delay of 3, 5, 10, 15 or 30 seconds. New installations use **At every start** and **5 seconds**. The timer runs after the first frame and the estimated display-ready time. A key stops automatic startup. Use ← or → and Enter to start once, or Ctrl+Enter to save a supported system as the default. Down selects the bottom controls.

An unset GRUB mode now means every start. Older installations represented the Space-only setting with an empty mode. Select that setting again to save it explicitly. An explicit off setting and saved delays are preserved. One-shot requests and recovery keep their existing routes.

After choosing Prism OS the selector supplies a static public frame to Plymouth while the system starts. Password entry and restore details are never saved. Disk unlock remains available. The greeter receives no boot animation marker.

Seven tests cover the Settings helper, command line, keyboard input and menu timing with a simulated clock.

## Physical restart on December 22

The Beta development PC ran Linux 7.4.0-prism-beta1 with prismos-startup 0.1.7, prismos-branding 0.1.274 and prismos-settings 0.1.301. The installed boot image matched the deployed selector, artwork and Plymouth script. GRUB used a hidden menu with zero timeout. Prism OS was the default, with Windows 11 and recovery available.

| Event | Seconds since kernel start |
| --- | ---: |
| Selector presented at 1920 × 1080 | 4.756 |
| Timer expired and selected Prism OS automatically | 9.756 |
| Static selector frame ready for Plymouth | 9.907 |
| Sign-in session started | 13.986 |

The measured countdown was 5.000 seconds. The saved handoff frame matched the reference render byte for byte. The journal for boot `d583362e-6f46-4275-ab00-c7ca969ca97a` showed no opening animation or second chooser. These measurements exclude firmware and GRUB. No external video was recorded to check the monitor for transient flashes.

## Recovery and measured boot

The default is now two system restore points. Change the limit under Recovery in Settings. Explicit user limits and the grace period for undo points still apply. File history and backups have separate retention policies.

GRUB records menu bodies in the TPM event log. Sharing kernel setup across entries and snapshot commands across restore points leaves room for the EFI stub to log the load options and initrd. The development PC also has two locally configured legacy rollback entries. Their repeated arguments were consolidated on that machine only. Both entries remain available.

## Historical measurements before animation removal

The comparison uses the original Beta selector boot and the revised one with the same kernel and NVIDIA driver. Times are seconds since kernel start, excluding firmware and GRUB. The earlier direct-to-sign-in experiment skipped the OS chooser and is excluded from this comparison.

| Event | Previous | Beta |
| --- | ---: | ---: |
| First Light ends and selector begins | 7.78 s | 5.85 s |
| Prism OS continues automatically | 11.36 s | 8.95 s |
| SDDM greeter session starts | 14.04 s | 13.18 s |

The final run logged 23 animation frames and a 1920 × 1080 selector handoff with no greeter overlay marker. The PC reported Windows and two restore points. Secure Boot remained enabled. The measured boot log went from 64,900 bytes with missing EFI events to 56,385 bytes including load options, initrd and successful exit from boot services. The running kernel command line was unchanged. Six startup tests and eight recovery tests passed.

These timings measure software events. Confirm the physical display transitions, Windows selection, encrypted disk unlock and fresh installation separately before release.
