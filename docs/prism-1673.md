# Prism OS build 1673

Task View uses two overlapping windows beside the Prism Start logo.
Settings and Welcome use the dynamic loader shipped with the private
Plasma runtime. Both preview editions include the Prism.Tasks component
and the matching taskbar applet.

![Settings opened from the Standard taskbar](prism/settings-1673.png)

## Live VM verification

Both amd64 images from `9e7ce6e5` passed the embedded media check, signed
reset manifest verification and SHA-256 comparison. The detached checksum
signatures verified with the archive key.

We booted both images under QEMU/KVM with UEFI, four virtual CPUs, 5 GiB
of RAM, virtio graphics and no network adapter.

- In Standard, we opened Settings from the taskbar, clicked Task View and
  saw the Settings window in Overview. We closed Settings and reopened
  it from Start. Welcome also opened in windowed mode. We used the matching
  ISO kernel and initramfs with a temporary serial console for diagnostics.
- In Offline, we booted through GRUB with the shipped live options. Win+I
  opened Settings and Win+Tab displayed it in Overview.

![Task View showing the Settings window](prism/overview-1673.png)

These tests cover live sessions. They do not exercise a fresh disk install.
