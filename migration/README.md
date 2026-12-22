# RC5.2.1 build 1682 in-place trial

This is a development-only upgrade for an unencrypted RC5.1 build 1680 amd64 installation with kernel 7.3.4+deb13-amd64, the Prism Btrfs subvolume layout, an ext4 boot partition and UEFI. It stages a complete package transaction on the installed disk. The existing system stays the default. The bridge belongs outside the shipped package tree because it needs the previous release's names.

## Build

Build prismos-base and prismos-installer from this checkout with dpkg-buildpackage. Place the verified Plasma 6.8.4 prism20 binary beside the output debs directory as prism-plasma68.deb. Start with clean image roots and trusted pools. Each later pool takes precedence.

```sh
python3 migration/assemble.py "$rc51/root" "$rc52/root" "$work/debs" \
  "$apt_cache" "$rc52/root/usr/share/prism-ssh" "$rc52/archive/pool/main" "$build1682"
```

Bundle the debs and migration directories together. Record the archive digest separately and verify it before extraction. The inner checksums catch corruption. They do not authenticate untrusted input. This test payload is separate from the public update feed.

## Trial and recovery

1. Make and test an independent backup of the installation, including EFI, boot files, home, app data and restore points. Save work, close applications, check for active package jobs and check the computer's power supply. Keep a copy of the decryption key in a secure location separate from the backup.
2. In a private root-owned extraction outside the user home, run `unshare --mount --propagation private bash migration/prepare.sh` as root. Require exit status 0. Package identity and diversion changes happen only in the candidate. The legacy package guard remains enabled. The destination uses native dpkg installation, checks every installed package and audits the full home snapshot. The installer does not replace the user's browser choice.
3. Review the log, the signed update channel and the boot and package checksums in .rc521-before on the top-level Btrfs mount. Use a private mount namespace with the root device mounted at subvolid=5. In that namespace run `TMPDIR=/run unshare --mount --pid --fork --net bash migration/trial.sh "$top" /boot` only after all checks succeed. This builds a fresh generic initramfs, adds one validated menu entry and writes GRUB next_entry last. Check that the original kernel, menu prefix and EFI boot order are intact. Never reboot into an incomplete candidate.
4. At the next boot verify BUILD_ID, the root and home subvolumes, package status, services, sign-in, desktop, apps and the update channel. The trial uses private copies of system data and excludes boot, EFI and disk swap from its mount table. Firmware autodiscovery can still mount the EFI partition at /efi. Avoid kernel updates, factory reset, boot configuration changes and hibernation during the test.
5. A normal restart after the trial returns to the original system. To cancel before boot, unset only the pending trial with `grub-editenv /boot/grub/grubenv unset next_entry` after confirming its value. The previous boot menu and environment are saved under /boot/prism-trial. Do not blindly copy these over later boot changes.
6. Trial edits stay in @home.rc521 and @.rc521. Mount them read-only from rescue media or a private top-level Btrfs mount and copy required changes to a separate folder for review. Never overwrite the original home wholesale. Keep both versions until all edits are accounted for. There is no automatic merge or permanent promotion.

A failed preparation can leave partial snapshots. Keep them for diagnosis and start from a verified clean state. Do not use the staged package marker alone to decide whether a candidate is ready. The independent home audit and original-system integrity checks also have to pass.
