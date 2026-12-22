# Beta boot test · December 22, 2026

The previous dual-boot installer turned on the every-start OS picker whenever it detected another system. That picker loaded NVIDIA, ran a separate copy of First Light and waited for the countdown. Plymouth then started its own animation.

Beta keeps OS selection on **Space** for new installs and preserves existing settings on upgrades. On the development PC we changed the saved preference from every start to Space. The optional chooser now takes input during display sync and hands the background to Plymouth for a single logo reveal. Password checks, restore access and the configured countdown remain available.

## Development PC

One boot per configuration, using the same kernel and NVIDIA driver. Times are seconds from kernel start, excluding firmware and GRUB. The service duration includes keyboard detection.

| Measurement | Previous | Beta |
| --- | ---: | ---: |
| Selector service duration | 10.71 | 1.14 |
| Plymouth start requested | 14.86 | 5.30 |
| SDDM greeter session started | 17.15 | 9.33 |
| systemd startup complete | 21.14 | 13.05 |

The greeter and weather service were active after restart. Settings detected both Windows and Prism OS, with Prism OS still the default. The test measured the direct path to sign-in on an unencrypted PC. It did not measure when the monitor first became visible.

Before release, check the display transitions in person, a fresh dual-boot installation, Space selection, encrypted disk unlock and the optional countdown on a slow external display.
