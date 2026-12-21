# Prism OS update channels

Prism OS 0.2 RC4.1 uses https://updates.sysvoid.com/prism with the stable and beta suites. Both publish Origin and Label as Prism OS. Settings changes the suite in /etc/apt/sources.list.d/wildos.sources. The scoped key is /usr/share/keyrings/prism-archive.asc. Debian security updates keep their own keys.

The Prism OS Archive fingerprint is ECF3 6410 5A17 2B4B 9725 D125 7855 FB39 10C4 CA75. The key expires December 19, 2029. Plan a signed rotation well before then. Never put private keys or unlock material in the repository or in an image.

## Original RC4 installations

The original RC4 lacks the new trust anchor. Use a trusted copy of tools/prism-rc4-migrate.sh. Its SHA-256 is 86048d9dd63323827bc4804c20279c176050f7c2b95ade8b333007469ed00a38. Verify the digest through an independent trusted channel before running sudo bash tools/prism-rc4-migrate.sh. The script checks the exact source, preserves the suite, backs up the earlier source and verifies the downloaded public key by digest. Restart after installation. This procedure is specific to Prism RC4. Leave unrelated distributions and custom mirrors alone.

## Public updates page

The [release history](https://updates.sysvoid.com/#whats-new) and Settings use `packages/wildos-base/files/notes.json`. The landing page links to that history. Keep ISO links in `docs/updates/index.html` accurate for the last signed image. The public JSON contains development builds ahead of the ISO. Settings shows installed builds in What's new and previews pending builds from the signed APT package versions.

### Numbered releases

Use PowerShell 7.5 or later with the full Git history. One release can cover many commits. Include one or more Git trailers like `Release-note: fixed[steamgames] Steam keeps its taskbar icon after a restart.` Categories are new, improved and fixed. The optional link is a page ID from Pages.qml. Use `Release-note: skip` for internal changes. Without trailers the preparation step drafts entries from commit subjects.

1. Run `./tools/prism-release.ps1 -Prepare` after committing the changes for a release. It groups commits since the last notes commit, increments the build, updates the wildos-base Debian revision and renders a preview in out/release-notes. Review the wording and merge duplicates in the JSON. Run the script without switches to validate and render again. Commit the JSON and Debian changelog together as the final release commit.
2. Build and test the updated wildos-base alongside the changed packages. Include it in each numbered update and image. Settings takes the highest installed wildos-* +r revision. Keep any WILDOS_REVISION equal to this release number. The first sign-in seeds the offline notes cache, preserves newer pending notes and offers an unread build once per account.
3. Run `./tools/prism-release.ps1 -Publish` to refresh the public feed and history before exposing the update in APT. This backs up both files locally and replaces notes.json first, then index.html. It reads the existing archive location or accepts an explicit absolute -WebRoot. Keep rooftop.webp and all archive directories in place. Signing and publishing the ISO and APT packages remain separate.

For the Windows ISO workflow, `./build-iso.ps1 --release` also prepares missing notes automatically. After review and commit, `./build-iso.ps1 --release --publish-notes` renders and publishes them on a successful build. Ordinary test builds reuse the existing number. With the staged Prism image workflow, prepare the release before building packages. prism-pack.sh checks the staged copy and revision before packing.

The dedicated archive starts under /updates/prism/. The original archive remains separate and its old signatures expire January 17, 2027. The first Prism metadata expires January 19, 2027. The Prism OS Archive Renewal Windows task checks both approved channels every six hours while the builder account is signed in. It refreshes dates within 14 days of expiration. It cannot approve package changes. Keep the builder online and check renew.log and task status.

Install tools/prism-renew.ps1 in the protected local signing directory with the public key, DPAPI unlock.xml, server.txt containing the archive dists path, wsl-user.txt containing the Debian WSL signer account and stable.approved and beta.approved containing the approved Release bytes. The script pins their hashes. After a reviewed promotion, update the corresponding approved file and hash together. Run with -TestSigning to exercise signing and verification locally without publishing. The WSL signing home is ~/.local/share/prism-archive. The encrypted export and account-bound unlock file protect against WSL loss only. Keep an independent offline recovery backup.

## Release procedure

1. Build a newer version of the affected wildos-* or prism-* package with a +prism revision. Keep the same package IDs so dpkg updates in place. Rebuild the private runtime and plugins together for KDE, Qt or private library updates.
2. Test the package set in an isolated VM. Check apt-get check, dpkg --audit, a simulated upgrade, a full reboot and sign-in. Test real GPUs before a general release.
3. Publish packages and signed APT metadata to beta first, using tools/prism-index.sh on a reviewed staging pool. Sign Release with detached and inline signatures outside the builder. Publish the pool first and InRelease last. Verify a beta installation before promoting identical artifacts to stable. Publishing source to GitHub alone does not update installed computers.
4. The helper below checks the two signed indexes and tests APT precedence with a synthetic package. It never installs the fixture. Run from the project root with the local Debian builder and curl.

```sh
mkdir -p out
for suite in stable beta; do
    case "$suite" in
        stable) index=InRelease; list=sysvoid-packages ;;
        beta) index=BetaRelease; list=beta-packages ;;
    esac
    url=https://updates.sysvoid.com/prism/dists/$suite
    curl --proto '=https' --proto-redir '=https' -fsSL "$url/InRelease" -o "out/$index"
    curl --proto '=https' --proto-redir '=https' -fsSL "$url/main/binary-amd64/Packages" -o "out/$list"
done
docker run --rm --network none -v "$PWD:/src:ro" -v "$PWD/out:/out:ro" wildos-builder bash /src/tools/test-prism-updates.sh
```

The initial archive has legacy +sysvoid versions. A negative pin blocks them. Installed versions remain candidates and upgrades cannot silently downgrade them. Debian updates including security fixes continue using Debian's signatures. Vendor apps, Flatpaks, optional drivers and Windows software have separate sources. The retired Wild OS app source is empty. Release notes are at /notes.json. The signed recovery image is /prism/latest/prism-os-amd64.iso with SHA256SUMS and SHA256SUMS.sig. The inner LiveOS/reset.sha256 manifest also needs a detached signature before final ISO assembly. A local repack alone produces an unsigned development image.

## Build inputs

The preview adds the 22 packages recorded in build/prism-next/updates.sha256. Use APT's download-only upgrade against the staged Debian base with its package status, archive keys, sources and preferences. Save those exact files in out/prism-upgrades. The refresh step verifies hashes before adding them to the offline package set. Recheck the upgrade plan and refresh the lock file when the available versions change.
