# RC6 Beta install pipeline

The Beta refresh uses a clean RC6 desktop filesystem in `root/`. This is a
desktop base, never a captured installation or a previously enrolled VM.
Run in a disposable Linux builder with the repository mounted at `/src`.
Keep release signing keys outside the builder.

## Inputs

* Stage the Debian archives listed in `boot-stack.sha256` under `dl/`,
  `pool/` and `ply/`. Use original Plymouth packages. The builder creates
  the Prism revision for compatibility with the desktop's console package.
* Provide the Prism Calamares build under `/install` and the installer and
  setup assets under `/prism`. The USB BIOS image uses the matching
  Rufus-compatible GRUB build under `/opt/prism-bios`. UEFI uses the Debian
  signed loader from the package pool.
* Provide the signed offline graphics archive under
  `extra/usr/share/prism-offline` if the base lacks the current cache.
  Keep the signed Debian kernel, its headers and the cached kernel version
  together. The 7.4 payload is installed and signed on the destination PC.

## Build and test

Run `bash /src/build/iso/beta/refresh.sh` in the work directory. This
checks the inputs, upgrades the base and builds the setup UI, helper and
selector. It also stages the USB loader, builds separate live and installed
boot images and generates the compressed root. Sign the recovery manifest
through the Beta release workflow before sealing the hybrid ISO. Run
`bash /src/build/iso/beta/verify-media.sh IMAGE TRUSTED_ARCHIVE_KEY` with
sbsigntool, xorriso, GRUB tools, sqv, isomd5sum and squashfs-tools available.

The USB generator selects a private Xorg session for Install. Try uses the
live desktop. The last Calamares job checks the root UUID against the
mounted device and fstab, prepares the kernel and driver, and runs
`target-boot` inside the destination. GRUB supplies the root UUID and
subvolume. Dracut copies the target crypttab and includes the detected
storage controller drivers without generating waits for unrelated mounts.
Only after checking the boot files does the installer register shim and
queue enrollment.

Use new EFI variables and blank disposable disks for each VM. Test both
the hybrid image and a FAT32 extraction, keeping Secure Boot enabled.
Remove the USB after enrollment. Check the countdown, disk unlock when
applicable, running kernel and first setup page. Test at 800×600 as well
as a larger resolution. Only the temporary setup process selects the
installer palette. A high contrast scheme retains priority.

## Flow 3 release builds

When using the 6.7.4 Screen development headers with the 6.8.4 runtime,
configure Settings with `-DPRISM_KSCREEN_COMPAT=ON` to use the config
validity check. Verify the resulting binary in the target with `ldd -r`.

For Stable, copy the tested root and media into an isolated directory.
Set the suite in the copy of `etc/apt/sources.list.d/prismos.sources` to
`stable`, discard the cached Beta channel indexes, and retain the local
SQLite repository and the RC6 graphics marker. Regenerate the squashfs,
media label, reset manifest and its signature before assembling the ISO.
Pass `stable` as the third argument to verify-media.sh. The default is Beta.
