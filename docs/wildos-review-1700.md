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
