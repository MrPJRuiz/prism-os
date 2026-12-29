# Wild OS review for the RC6 first-login builds

Reviewed the subjects and changed paths of all 381 commits in
`b5ddf6ef..77805bb0` on wildorigins/wildos main. The range changes 4,049
files. This is a compatibility triage with targeted patch review. It does
not certify every upstream change. Reproduce the inventory with
`git log --reverse --format='%h %s' --name-only b5ddf6ef..77805bb0`.

## Included in f9ad5a58

* **456ee672** provides one retry when initial setup exits within 30 seconds
  and the setup marker still exists. The Prism version keeps the Wayland
  wrapper and requests software rendering on the retry.
* **9d0036e5** defers startup work until the shell draws. Prism already
  has a shell marker. For gaming setup we also require two successful
  KWin and Plasma probes in the same active session. This avoids changing
  the global splash, shutdown and autostart order.

The NVIDIA trial fix is specific to Prism. It excludes the setup account,
binds the timeout to a real graphical session and checks the shell of
that session. Reinstalling from the signed cache supports the RC6 pair of
Debian 7.4 and Prism 7.4.0-prism-beta4 kernels with matching headers.

## Recommended follow-up

| Commit | Recommendation | Test before integrating |
| --- | --- | --- |
| 0a82b165 | Stage replacement initramfs files and swap them atomically. Prism still invokes dracut directly in package hooks. | Interrupt an update and fill a separate /boot. Verify both the signed fallback and Prism boot. |
| e60aff51, c92072ff | Coordinate restart with active installs and expose interrupted transactions in Store. | Exercise Settings, Steam, APT and offline updates during shutdown. |
| 7466b91c, 9948a104 | Check the shortcut crash and Flatpak startup fixes against the shipped KDE and Flatpak versions. | Verify package patch levels before carrying downstream patches. |
| 91dc88c3, ed912f27 | Evaluate touchpad resume and lazy System History loading independently. | Test a lid-switch laptop and a large history database. |
| d5e0dbca, d1ea72af | Evaluate Broadcom support together with its hardware exclusions. | Verify licensing, offline packaging, DKMS and Secure Boot on affected cards. |

## Held back

Keep Prism's installer, branding, app selection and update signing flow.
Upstream's setup choices and package names differ. In particular, do not
import the disk/account password change (0ca744a8), the PCI DMA boot
exception (9de1828c) or NetworkManager readiness change (5adeb0ae)
as part of a graphics startup fix. These need separate hardware or
migration testing. No upstream branch was merged over Prism.

## Verification of the local first-login images

Both RC6 1700 candidates use source revision `f9ad5a58`. The Stable and
Beta names identify the configured repositories. These builds have not
been promoted to either update channel.

| Image | SHA-256 |
| --- | --- |
| Beta | `16deba1a85eb07e4e23b767b1c771d4ba32fc75a2bf8015d6e44335a356be78f` |
| Stable | `932bbe2f68d59847cd0f6e470a3ef6581bbfdae52e97054e13642679f62b4aaf` |

* Each QEMU guest installed from a USB image onto a blank virtual NVMe
  disk with the network link down. Both captures contained only the pcap
  header. After enrollment, both booted with Secure Boot enabled and
  reported Linux 7.4.0-prism-beta4.
* With networking restored, both stayed in the wizard past 90 seconds,
  drew Plasma before gaming progress appeared, and completed Easy
  Anti-Cheat, Steam and GE-Proton 11-20 in order. The second boot retained
  the selected Proton version. No games or third-party accounts were used.
* An existing RTX 3090 installation was repaired separately. Plasma and
  Vulkan used NVIDIA 620.85.02 after reboot. The driver trial passed.
  Firmware Secure Boot was disabled for this hardware test.
* Outstanding issue on both images: the first session failed to open
  KWallet. The shipped D-Bus interface did not expose the helper's
  `pamOpen` method. After a password sign-in there were no failed units,
  but the wallet still reported closed. Verify the current KWallet PAM
  integration before a release that promises automatic wallet unlock.
