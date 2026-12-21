# Prism OS build 1672

The default light and dark themes share 16 new designs and a separate
full Recycle Bin icon. Branded applications can still use their own icons.

![Start menu in the Standard live VM at night](prism/icons-1672.png)

## Verification

Both amd64 ISOs from `1e28a24f` passed the embedded media check, reset
manifest verification and SHA-256 comparison. The detached checksum
signatures verified with the Prism archive key.

We ran both live editions in QEMU/KVM with UEFI, four virtual CPUs,
5 GiB RAM, virtio graphics and no network adapter. Both showed the Sysvoid
greeting and reached the desktop. We opened Start in each guest to check
the pinned icons, including Files, Store, Settings, Terminal and Mail.

- Standard used the ISO kernel and initramfs with a temporary serial console.
  The installed branding package was `0.1.266+prism5`. Its scalable SVG
  checksums matched the tested package. The package audit was clean and
  systemd reported no failed units. We advanced the clock to check the
  transition from day to night with Start open.
- Offline booted through its own GRUB menu with the shipped live options.
  [View the Offline desktop](prism/desktop-1672.png).

These checks cover live sessions. They do not exercise a fresh disk install.
