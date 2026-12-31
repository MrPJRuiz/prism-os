# RC6 Beta install pipeline

The Beta refresh uses a clean RC6 desktop filesystem in `root/`. This is a
desktop base, never a captured installation or a previously enrolled VM.
Run in a disposable Linux builder with the repository mounted at `/src`.
Keep release signing keys outside the builder.

Use the eight Debian trixie GRUB packages in `boot-stack.sha256` together
in `pool/`. Replace the old GRUB inputs before running `refresh.sh`.
The staging step needs the builder's /dev and /proc mounts from that script.
Rebuild the Settings, branding and report packages from the same checkout.

On the Z790 AORUS ELITE AX with FQb firmware, the signed 2.14-5 loader
reproduced a disabled kernel Secure Boot state. Debian 2.12-9+deb13u4
restored enforcement with unchanged shim, Debian 7.4 kernel and MOK lists.
Retest any newer loader with the normal menu and NVIDIA before changing
the package set. Run `sudo python3 tools/check-secureboot-handoff.py`
after boot. The firmware can lose the runtime variable even on successful
boots, so compare shim, the current kernel log, lockdown and module trust.

## USB startup checks

Boot the USB in UEFI mode with networking disconnected. Check that License
opens while the graphics helper is still probing. If the probe fails, use
**Retry hardware check** on Graphics. A retry should recover without losing
the selected disk or reusing an old enrollment code. For slow media, try
**Check this USB stick**. For display problems use **Advanced → Install with
safe graphics**. Keep the USB connected until installation finishes.

When firmware and Linux disagree, check the actual validation state after
enrollment with `mokutil --sb-state` and `journalctl -k -b | grep -i secureboot`.
A signed kernel alone does not prove enforcement. The installer must still
prepare signatures when firmware reports On and the live kernel reports Off.

For two firmware menu labels on one drive, compare `efibootmgr -v` with
`lsblk -o NAME,MODEL,PARTUUID,MOUNTPOINTS`. Check the EFI partition GUID
and the loader paths. Prism registers `EFI/prismos/shimx64.efi` and keeps
`EFI/BOOT/BOOTX64.EFI` for recovery. Some firmware lists the latter as
UEFI OS. Do not delete entries or loaders based on the display name.

### Optional fallback visibility

From the installed system booted through **Prism OS**, run
`sudo /usr/libexec/prismos/prism-efi --check-fallback`. This only inspects
the saved entries. A firmware-generated menu item without a matching saved
entry cannot be hidden this way. Leave it in place.

If the check identifies a visible duplicate and you want to hide its manual
menu choice, use `sudo /usr/libexec/prismos/prism-efi --hide-fallback`.
To undo it, use `sudo /usr/libexec/prismos/prism-efi --show-fallback`.
These commands change only the saved entry's UEFI hidden flag. The installer
never sets this automatically. Firmware can ignore or recreate the entry.
Keep a bootable USB available because a hidden option cannot be selected
manually on firmware that honors the flag.

## Inputs

* Rebuild the separate mokutil-shim with build/offline/graphics-tools.sh
  whenever mokutil-shim-status.patch changes. Stage the resulting client
  under extra/ or set PRISM_MOK_CLIENT. The tool uses shim's boot snapshot
  when the firmware loses the SecureBoot runtime variable. It still
  requires MokManager confirmation and never sets the Secure Boot state.
  New certificates identify the disk by a digest of its WWN and the boot
  partition by PARTUUID. On a subsequent reinstall, the first user can
  review stale keys after the new kernel boots. Keep keys for offline
  copies or old backups you intend to boot. Untagged keys need manual review.

  Test with the standard EFI variables and with a machine that exposes
  SecureBoot only through shim. Check the pending driver
  certificate with /usr/libexec/prismos/mokutil-shim --list-new before
  reboot. A failed enrollment leaves a diagnostic in
  /var/log/prismos-enrollment.log on the installed system. Preserve pending
  requests and BootNext. After confirmation, check the running kernel,
  the driver certificate with mokutil --test-key, the kernel log, lockdown
  and the loaded NVIDIA modules before reviewing obsolete certificates.

* Build the 1704 base and native Flow 3 bundle first. Put both
  in /out/beta-1704/build or set PRISM_BETA_PACKAGES to their directory.
  The refresh verifies their hashes and installs only existing Prism
  packages offline. Build /tmp/ui-installs from packages/prismos-installs
  alongside /tmp/ui-settings before collecting the desktop overlay.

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
  together. The destination retains the original Debian signature.

## Build and test

Build 1704 uses Debian Experimental linux-signed-amd64 7.4+1~exp1
(binary linux-binary-7.4-amd64 7.4-1~exp1) for USB, recovery and the
installed OS. Run stage-kernel.sh before sealing the root. Keep the
SHA-256 in stage-kernel.sh and verify-media.sh in sync with the verified
Debian package. No local kernel certificate is required. Test a VM with
built-in graphics without a code, then check driver-only enrollment on
supported NVIDIA or Broadcom hardware. Keep GCC 16.2 for offline DKMS.
Fresh Stable and Beta images carry /etc/prismos/single-boot. Their GRUB entries
load the same installed Debian kernel for normal, safe graphics and
startup manager modes. Recovery remains an explicit user action. The
installer registers only the vendor shim. Enrollment reuses that shim.
A firmware registration failure must stop installation. The USB still
needs its standard removable-media loader. Do not remove loaders from
shared EFI partitions or opt existing PCs in during package upgrades.

Test on fresh EFI variables with no NIC, then with NAT. Before first
boot inspect the virtual disk ESP for just EFI/prismos. Confirm there
is no second Prism entry and check the running kernel, Secure Boot and
lockdown after login. Compare the boot ID, shim snapshot and raw runtime
EFI variables on affected hardware before attributing a regression to a
kernel or reporting a successful fix.
Update the four kernel metapackages, versioned packages, build tools,
headers and linux-libc-dev together when changing the USB kernel.
Re-index the offline repo with the matching headers, kbuild and libc
development package, sign InRelease, and set its kernel marker to the new ABI.
Keep the system Python ABI used by APT and Calamares. Python 3.15 is
available separately as python3.15.

Set PRISM_GAMING_CACHE to the output of build/offline/fetch.py. The
installer copies GE-Proton 11-20 and Steam Linux Runtime 4 from pool/gaming
using the hashes in the compressed root. This keeps each file below the
FAT32 limit. GE includes DXVK v3.2.1-11-g104cf5c7 and VKD3D-Proton
v3.2-4-gf5210c14b for both x86 and x86-64. Valve's official Proton is a
separate Steam depot. Steam sign-in and game downloads still need a network.

Boot the USB under Secure Boot without a NIC, select Install, and finish
an install to a disposable disk. Repeat from Try with a NIC attached.
Check /proc/PID/net/dev for the Calamares process. Only loopback should
be present. The direct Install session also masks network activation and
background refresh timers for that boot only. An offline installation
must never attempt a driver download if the signed cache is missing.

For external signing, set PRISM_RESET_SIGNATURE to the detached signature
outside the media tree and PRISM_ARCHIVE_KEY to the trusted public key.
Use the same PRISM_MEDIA_NAME used when generating the signed manifest.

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

## Still Light 1704 for Stable and Beta

Start with a clean Beta staging tree, never a disk from the test VM.
Check the archive signatures, the Packages digest and the 1704 base and
native bundle against that index. Refresh the cached channel InRelease and
Packages in the image with those same files. Use sync-desktop.sh with
the build mounts from refresh.sh to install the signed packages offline.
Base, branding, settings and shell use r1704. Startup stays at r1703. Installs and Proton stay at r1701. The native Settings binary
comes from the checked bundle. Preserve the Still Light USB assets and
regenerate the target initramfs as in stage.sh before squashing.
Run check-still-light.py against root and media. Sign the new reset
manifest and ISO checksum. Verify the final media with verify-media.sh.
Test fresh Secure Boot installs on separate disks, first with no NIC and
then with a connected NIC. Check the package versions, account creation,
boot and Settings after installation.

## Earlier Still Light local Beta preview

Use a separate copy of the prepared 1702 Beta root and media. Build
`packages/prismos-shell/screensaver/module` with the matching native Qt SDK,
including ShaderTools. Before running squash.sh in the copy, run

```sh
bash /src/build/iso/beta/still-light.sh root /path/to/build/module/PrismOS/ScreenSavers media
```

The staging helper keeps the native Plasma panel port and verifies the
installed launcher files, weather service, wallpaper sizes and saver module.
Use the Still Light suffix on the ISO. Recreate and sign the reset manifest
and verify the finished image. This local preview keeps the 1702 package
baseline. Rebuild the signed desktop packages before channel publication.

The 1703 Glass image defaults to a full-width taskbar with centered launchers. The default five-minute saver begins
at the current solar phase and crossfades through the day. Login weather uses
the existing service and omits expired or unavailable observations.
Fresh accounts default to a 12-hour clock and Fahrenheit. Explicit temperature
choices override the default on the lock screen, top bar and weather widget.
