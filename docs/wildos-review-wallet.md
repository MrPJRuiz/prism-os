# RC6 local test images from c6ab7fb3

Both use the 1700 package baseline. They carry local overrides for testing.
The channel in the filename selects the configured repository. Neither
image is published and no update channel or Stable branch was changed.
Package upgrades can supersede these overrides. Rebuild the affected
packages and test Settings upgrades from the previous release before
promoting either image.

| Candidate | SHA-256 |
| --- | --- |
| Beta | cbec50414a28395cdefe6ee9909228be6561bb107ffe015c3572b8d6cb8f08db |
| Stable | e9b7b8e7a235f8539657a4c7e082e500a11e99e22f97f74ed18335b74ceb663b |

## Build and review

Run `build/prism-next/native/login-build.sh` with the four pinned archives
and a new output directory in the native SDK. Use kwin-dev and libkwin6
4:6.8.4-3, Plasma Workspace 6.8.4 upstream source, and the unmodified Debian
broadcom-sta-dkms 6.30.223.271-33 amd64 package. Set PRISM_LOGIN_BIN to
that output in the ISO builder and use the RC6 squash and media scripts.
The second SDK build matched the executable code sections. Embedded data
in the three QML applications differed, so builds are not bit reproducible.

* 0a82b165 replaces boot images only after copying and comparing a staged
  candidate. Run `build/iso/beta/test-rebuild-startup` to exercise errors,
  interruption, a short write and a simulated full filesystem.
* e60aff51 and c92072ff coordinate shutdown and installer activity. The
  6.8.4 patch preserves KDE's duplicate request handling. In a disposable
  test root, `build/iso/beta/test-install-wait` uses private buses to check
  the order of the restart notice, completion and session close request.
* 91dc88c3 restores a touchpad disabled by a lid event. Eight Qt tests
  passed. ed912f27 moves History reads off the UI thread. Settings ran
  offscreen with 20,000 generated events without History QML errors.
* d5e0dbca and the IBT exclusion from d1ea72af use the offline cache.
  A disconnected test root installed the driver, then rebuilt and signed
  wl for 7.4-amd64 and 7.4.0-prism-beta4 with a disposable certificate.
  Both signers matched. Test real Broadcom reception and lid hardware
  before release. Do not disable IBT to enable Wi-Fi.
* 7466b91c is covered by KDE 6.32's bounded shortcut reader. The Prism
  Flatpak package already carries the rename fix covered by 9948a104.
  The held-back changes in wildos-review-1700.md stay separate.

## Runtime verification

The dev PC opened its default KDE Secrets collection and the updated
wallet service exited successfully. The test used the existing password
session and a disposable wallet on a private bus. No real wallet was reset.

The two local ISO files passed the media checks. Windows and VM copies
matched the digests above. Both detached checksum signatures verified.
Both QEMU installations used a blank NVMe disk, the ISO as USB storage,
OVMF Secure Boot and a disconnected link. Each installer packet capture
was 24 bytes, the empty capture header.

The Stable live session stayed black after ACPI poweroff following the
successful install. QEMU was stopped after over 90 seconds without disk
writes. A second Stable USB boot powered off normally at the license page.
The post-install live shutdown issue remains unexplained.

After enrollment, both installed systems reported Secure Boot enabled,
Prism 7.4.0-prism-beta4 and no failed system or user units. GE-Proton
11-20 was installed and pinned. The default collection reported Locked
false on the first automatic desktop and again after a Plasma restart
and password login. Both installed desktops powered off through Plasma.
