# Beta boot test · December 22, 2026

The development PC starts First Light, then displays **Choose what to start**. The selector uses the existing Prism OS, Windows and Restore points tiles according to what is available. Select a tile with the arrow keys and press Enter. Pressing an arrow during First Light advances to the selector and preserves that input.

The animation runs for up to 0.96 seconds once the graphics driver is ready. The default three-second countdown overlaps external display sync. A slow display can extend the wait to allow at least 1.5 seconds after the estimated sync time. Longer configured timers retain their full duration. After selection, Plymouth keeps the confirmed selector frame and handles disk unlock. The greeter skips its extra animated overlay.

New installations use this flow. Existing PCs keep their preferences in **Settings → System → Start-up disk**. Set the selector to appear every start with a three-second wait to match this test.

On NVIDIA systems with a suitable firmware framebuffer, First Light and the picker share that display. This avoids changing modes during the reveal. If the firmware display is unavailable or too small, the selector still uses native graphics. After selection the picker redraws the public tiles without interactive hints and passes that image to Plymouth. Password entry screens are never saved.

## Recovery and measured boot

The default is now two system restore points. Change the limit under Recovery in Settings. Explicit user limits and the grace period for undo points still apply. File history and backups have separate retention policies.

GRUB records menu bodies in the TPM event log. Sharing kernel setup across entries and snapshot commands across restore points leaves room for the EFI stub to log the load options and initrd. The development PC also has two locally configured legacy rollback entries. Their repeated arguments were consolidated on that machine only. Both entries remain available.

## Development PC

The comparison uses the original Beta selector boot and the revised one with the same kernel and NVIDIA driver. Times are seconds since kernel start, excluding firmware and GRUB. The earlier direct-to-sign-in experiment skipped the OS chooser and is excluded from this comparison.

| Event | Previous | Beta |
| --- | ---: | ---: |
| First Light ends and selector begins | 7.78 s | 5.85 s |
| Prism OS continues automatically | 11.36 s | 8.95 s |
| SDDM greeter session starts | 14.04 s | 13.18 s |

The final run logged 23 animation frames and a 1920 × 1080 selector handoff with no greeter overlay marker. The PC reported Windows and two restore points. Secure Boot remained enabled. The measured boot log went from 64,900 bytes with missing EFI events to 56,385 bytes including load options, initrd and successful exit from boot services. The running kernel command line was unchanged. Six startup tests and eight recovery tests passed.

These timings measure software events. Confirm the physical display transitions, Windows selection, encrypted disk unlock and fresh installation separately before release.
