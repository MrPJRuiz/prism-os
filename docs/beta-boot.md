# Beta boot test · December 22, 2026

The development PC starts First Light, then displays **Choose what to start**. The selector uses the existing Prism OS, Windows and Restore points tiles according to what is available. Select a tile with the arrow keys and press Enter. Pressing an arrow during First Light advances to the selector and preserves that input.

The animation runs for up to 0.96 seconds once the graphics driver is ready. The default three-second countdown overlaps external display sync. A slow display can extend the wait to allow at least 1.5 seconds after the estimated sync time. Longer configured timers retain their full duration. After selection, Plymouth keeps the background and handles disk unlock. The greeter skips its extra animated overlay.

New installations use this flow. Existing PCs keep their preferences in **Settings → System → Start-up disk**. Set the selector to appear every start with a three-second wait to match this test.

## Development PC

One unattended boot per configuration on the same kernel and NVIDIA driver. Times are seconds since kernel start, excluding firmware and GRUB. The earlier direct-to-sign-in experiment skipped the OS chooser and is excluded from this comparison.

| Event | Previous | Beta |
| --- | ---: | ---: |
| First Light ends and selector begins | 9.70 s | 7.59 s |
| Prism OS continues automatically | 14.74 s | 11.19 s |
| SDDM greeter session starts | 17.15 s | 13.81 s |

The final run logged 23 animation frames, a successful selector handoff and no greeter overlay marker. The development PC reported Windows and recovery available. All six startup tests passed.

These timings measure software events. Confirm the physical display transitions, Windows selection, encrypted disk unlock and fresh installation separately before release.
