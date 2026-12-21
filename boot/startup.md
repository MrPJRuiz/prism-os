# Startup and installation reference

## Prism OS VM observations

The offline test used UEFI, Secure Boot off, four virtual CPUs, 6 GiB RAM,
one empty 80 GiB virtual disk and no network adapter. The Prism OS ISO had
SHA-256 `3a67fbb813b1ff82eb04f2479417db6938d18de6986af61223cc10ea80347d17`.

1. **Installation** opened with a logo and a six-step wizard over a scenic
   background. The left rail tracked licence, readiness checks, keyboard,
   disk, encryption and review. The last page listed the erase scope and
   provided a change link for each decision. A progress view tracked disk
   preparation, encryption, system files, settings and startup configuration.
2. **Disk layout** on this path was a 512 MiB EFI partition, a 1 GiB ext4
   boot partition and a LUKS2 partition using the remaining space. We kept
   encryption enabled and skipped the optional recovery key in the test VM.
3. **First boot** loaded the installed EFI shim and GRUB. The normal menu
   was hidden. A tracing animation filled the logo, then the logo shrank
   above the password field. After unlock, a second wizard covered region
   and language, connectivity, local account, appearance, migration and
   privacy. We skipped networking and reached the desktop without rebooting.
4. **Normal restart** showed the logo and unlock prompt again. With disk
   sign-in selected, one password led directly to the desktop.
5. **Optional chooser** appeared when we selected the GRUB Start-up manager
   entry for one boot. That entry launches the Linux kernel and initramfs
   with a manager flag. The graphical chooser appeared before disk unlock.
   It showed a single centred OS tile, a default marker, keyboard hints,
   firmware settings and shutdown. Enter continued to unlock and the desktop.
   Holding Space did not reliably invoke it in QEMU. Multi-boot, restore
   points, recovery-key use and Secure Boot were not tested.

## Prism implementation goals

- Keep the installation media choices separate from installed boot targets.
  On an installed single-system machine, start Prism directly by default.
  Retain an accessible boot menu and a keyboard path to recovery.
- Use the waving Sysvoid pair on their glass prism during startup. Keep unlock, errors and keyboard
  feedback legible throughout transitions. Retain a text fallback.
- For a full graphical chooser, evaluate an early Linux interface with GRUB
  as a fallback. Only show detected, supported targets and usable snapshots.
- Use the blue-sky setup artwork in both wizards. Provide a clear erase
  review, explicit confirmation and a progress timeline. Offer recovery-key
  guidance when encryption is selected.
- Defer account creation and Plasma personalisation to first start. Allow
  offline setup. Offer taskbar placement, appearance and accent previews,
  the four offline 4K wallpaper scenes. Omit Windows
  app integration. Evaluate disk unlock and desktop sign-in separately before
  offering a combined option.

## Prism boot greeting

The packaged theme uses the prismos Plymouth ID to keep existing boot and
disk-unlock configuration working. The character art and wordmark are static.
Only the small wrist tile changes during a wave. Regenerate the PNGs with
`node tools/build-boot.mjs` with @napi-rs/canvas available. The package
build uses the checked-in files directly. Run `node tools/test-boot.mjs`
to check the standalone and packaged themes.

The generic live initramfs must include the local Yama override when one is
present. Without it the distribution applies ptrace_scope 3 before the root
filesystem mounts, and the gaming profile cannot apply its configured level.
Check both initramfs and system logs after changing the boot image.
