# Prism OS update channels

[Refraction RC6](rc6.md) ships Flow 3 on Stable 1701 and Beta 1704. Use the [Flow 3 upgrade](../build/prism-next/native/flow3/README.md) for installed RC6 systems. The [stable branch](https://github.com/MrPJRuiz/prism-os/tree/stable) tracks the published source. Beta ISO 1703 includes the Still Light desktop. For Still Light, install Beta update 1704 in Settings and restart. Open Prism OS Update, review any app removals and schedule the offline update. Restart again. Existing systems retain their signed kernels. Build 1701 includes the optional prismos-kernel-payload archive for installer builds. The installer and boot-image changes apply to new installations from the corresponding ISO.

RC6 and later use https://updates.sysvoid.com/prism/prismos with the stable and beta suites. Both publish Origin and Label as Prism OS. The source file is /etc/apt/sources.list.d/prismos.sources and the scoped key is /usr/share/keyrings/prism-archive.asc. Debian security updates keep their own keys.

The signed recovery image is available at https://updates.sysvoid.com/prism/prismos/latest/. Keep every package referenced by either signed index, including unchanged dependencies built before RC6. Serve website artwork and illustrated guides from WordPress uploads under prism-os/rc6/.

The Prism OS Archive fingerprint is ECF3 6410 5A17 2B4B 9725 D125 7855 FB39 10C4 CA75. The key expires December 19, 2029. Plan a signed rotation well before then. Never put private keys or unlock material in the repository or in an image.

## Public updates page

Develop on [Beta](https://github.com/MrPJRuiz/prism-os/tree/beta). Keep Stable packages, source and media at the approved version until an explicit Stable release request. The installed updater queries the signed APT suites and the sysVoid release feed. GitHub hosts source code, issues, release announcements and copies of the checksum files. A branch change alone never delivers a package update.

For the older private runtime only, keep the matching `prism-sdk` container available for Settings, Welcome and Shell updates. The channel build attaches the private Plasma components to their Debian packages and staging checks their presence. Use these same packages in the image before installing runtime revision 20. Run `python3 tools/test-prism-security-schedule.py` in the Debian builder to test the background updater without installing anything.

The [release history](https://updates.sysvoid.com/#whats-new) and Settings use `packages/prismos-base/files/notes.json`. The landing page links to that history. Keep ISO links in `docs/updates/index.html` accurate for the last signed image. The public JSON contains development builds ahead of the ISO. Settings shows installed builds in What's new and previews pending builds from the signed APT package versions.

### Numbered releases

Use PowerShell 7.5 or later with the full Git history. One release can cover many commits. Include one or more Git trailers like `Release-note: fixed[steamgames] Steam keeps its taskbar icon after a restart.` Categories are new, improved and fixed. The optional link is a page ID from Pages.qml. Use `Release-note: skip` for internal changes. Without trailers the preparation step drafts entries from commit subjects.

1. Run `./tools/prism-release.ps1 -Prepare` after committing the changes for a release. It groups commits since the last notes commit, increments the build, updates the prismos-base Debian revision and renders a preview in out/release-notes. Review the wording and merge duplicates in the JSON. Run the script without switches to validate and render again. Commit the JSON and Debian changelog together as the final release commit.
2. Build and test the updated prismos-base alongside the changed packages. Include it in each numbered update and image. Settings takes the highest installed prismos-* +r revision. Keep any PRISMOS_REVISION equal to this release number. The first sign-in seeds the offline notes cache, preserves newer pending notes and offers an unread build once per account.
3. Run `./tools/prism-release.ps1 -Publish` to refresh the public feed and history before exposing the update in APT. This backs up both files locally and replaces notes.json first, then index.html. It reads the existing archive location or accepts an explicit absolute -WebRoot. Keep rooftop.webp and all archive directories in place. Every ISO publication also requires a signed package update for the same channel. Test the previous installed image, check the Settings offer, and verify the signed public package index, versions and downloads before announcing completion. Keep Stable unchanged for Beta-only releases.

For the Windows ISO workflow, `./build-iso.ps1 --release` also prepares missing notes automatically. After review and commit, `./build-iso.ps1 --release --publish-notes` renders and publishes them on a successful build. Ordinary test builds reuse the existing number. With the staged Prism image workflow, prepare the release before building packages. prism-pack.sh checks the staged copy and revision before packing.

The Prism OS Archive Renewal Windows task checks both approved channels every six hours while the builder account is signed in. It refreshes dates within 14 days of expiration. It cannot approve package changes. Keep the builder online and check renew.log and task status.

Install tools/prism-renew.ps1 in the protected local signing directory with the public key, DPAPI unlock.xml, server.txt containing the path ending in /updates/prism/dists used to locate the prismos subdirectory, wsl-user.txt containing the Debian WSL signer account and prismos-stable.approved and prismos-beta.approved containing the approved Release bytes. The script pins their hashes. After a reviewed promotion, update the corresponding approved file and hash together. Run with -TestSigning to exercise signing and verification locally without publishing. The WSL signing home is ~/.local/share/prism-archive. The encrypted export and account-bound unlock file protect against WSL loss only. Keep an independent offline recovery backup.

## Incremental releases from RC6

Use PowerShell 7.5 on the signing workstation. The Debian builder needs the reviewed tree at /src, the output directory at /out, and a package status file from the target installation. Keep signing material outside those mounts. Run the numbered notes preparation above once, review the entries, and check package revisions against the previous release. Commit all package sources, including new files. Pass -Baseline with the last published commit if an intervening notes commit was never released.

```powershell
./tools/prism-channel.ps1 -Action Build
./tools/prism-channel.ps1 -Action Stage -Builder prism-audit89 -ReferenceStatus /work/audit89/replay/root/var/lib/dpkg/status
```

The tool detects changes under packages and builds the matching primary binary for each changed source package. Review secondary binaries, shared libraries, external assets and SDK changes separately. Stop if they need additional packages. Check the simulation, staged Packages and Release, version numbers, and maintainer scripts before signing. For a retry, archive the previous output outside the staging directory first.

Publish the reviewed Beta with `./tools/prism-channel.ps1 -Action Publish -ApprovedRelease <SHA256>` using the staged Release digest. The tool checks the staged notes, uploads immutable package files, signs and verifies both indexes, publishes the update history, and replaces InRelease last. It updates the signing workstation's renewal pin. Mirror the new pin in tools/prism-renew.ps1. The public history follows the notes automatically. Keep any edition-specific website copy accurate separately.

On a test PC make a restore point under Settings → System → Recovery. Select Beta in Settings → Updates. Check again, review the entire list including other vendors, then install. Restart if requested. Confirm the build in Update history and What's new. Run `python3 prism-verify-installed.py installed.json` on the test PC with the verifier from tools and the manifest from out/beta-<build>. The verifier reports incomplete installs, mismatched package versions, dependency problems and stale release notes. If the update fails, inspect Update history and the PackageKit journal. Use Recovery → Restore points → Go back if necessary. Changing channels alone does not downgrade installed packages.

Only after approval, run `./tools/prism-channel.ps1 -Action Promote` to stage the exact approved Beta packages for Stable. Review that separate Release digest. Pass it to `-Action Promote -ApprovedRelease <SHA256>` to sign and publish Stable. The tool checks each package against Beta again and refuses to drop or downgrade existing Stable packages. Each publication keeps a local copy of the prior metadata and renewal policy and restores those files on a caught publication error. If interrupted, check the public signatures and notes against the backups before retrying.

## Release procedure

1. Build a newer version of the affected prismos-* or prism-* package with a +prism revision. Keep the same package IDs so dpkg updates in place. Rebuild the private runtime and plugins together for KDE, Qt or private library updates.
2. Test the package set in an isolated VM. Check apt-get check, dpkg --audit, a simulated upgrade, a full reboot and sign-in. Test real GPUs before a general release.
3. Publish packages and signed APT metadata to beta first, using tools/prism-index.sh on a reviewed staging pool. Sign Release with detached and inline signatures outside the builder. Publish the pool first and InRelease last. Verify a beta installation before promoting identical artifacts to stable. Publishing source to GitHub alone does not update installed computers.
4. Run the following command from the project root. It checks both live signed indexes and uses synthetic packages to verify that APT prefers the Prism archive and rejects incompatible packages. No packages are installed.

```sh
docker run --rm -v "$PWD:/src:ro" prismos-builder bash /src/tools/test-prism-updates.sh
```

For an offline test, mount a verified archive snapshot and pass its directory containing `dists/` as the first argument to the script. The snapshot must include uncompressed package lists and unexpired InRelease signatures.

The initial archive has legacy +sysvoid versions. A negative pin blocks them. Installed versions remain candidates and upgrades cannot silently downgrade them. Debian updates including security fixes continue using Debian's signatures. Vendor apps, Flatpaks, optional drivers and Windows software have separate sources. The retired Prism OS app source is empty. Release notes are at /notes.json. The signed recovery image is /prism/prismos/latest/prism-os-amd64.iso with SHA256SUMS and SHA256SUMS.sig. The inner LiveOS/reset.sha256 manifest also needs a detached signature before final ISO assembly. A local repack alone produces an unsigned development image.

## Build inputs

The preview adds the 23 packages recorded in build/prism-next/updates.sha256. Use APT's download-only upgrade against the staged Debian base with its package status, archive keys, sources and preferences. Save those exact files in out/prism-upgrades. The refresh step verifies hashes before adding them to the offline package set. Recheck the upgrade plan and refresh the lock file when the available versions change.
