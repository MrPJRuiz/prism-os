# Beta boot selector · December 22, 2026

Normal starts go directly to **Choose what to start** after firmware, hidden GRUB and early hardware initialization. There is no opening animation. The selector uses the PC's available systems and recovery options. The background is static. The countdown at the bottom names the default system.

Under **Settings → System → Start-up disk**, choose the default system and select a delay of 3, 5, 10, 15 or 30 seconds. New installations use **At every start** and **5 seconds**. The timer runs after the first frame and the estimated display-ready time. A key stops automatic startup. Use ← or → and Enter to start once, or Ctrl+Enter to save a supported system as the default. Down selects the bottom controls.

An unset GRUB mode now means every start. Older installations represented the Space-only setting with an empty mode. Select that setting again to save it explicitly. An explicit off setting and saved delays are preserved. One-shot requests and recovery keep their existing routes.

After choosing Prism OS the selector supplies a static public frame to Plymouth while the system starts. Password entry and restore details are never saved. Disk unlock remains available. The greeter receives no boot animation marker.

Seven tests cover the Settings helper, command line, keyboard input and menu timing with a simulated clock. The development PC has the five-second timer, Prism OS as default, Windows 11 and recovery available. The installed boot image and generated GRUB configuration were inspected. A physical restart is still needed to measure this revision.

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
