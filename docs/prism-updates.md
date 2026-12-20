# Prism OS update channels

The Updates page changes the suite in /etc/apt/sources.list.d/wildos.sources. Both stable and beta use https://updates.sysvoid.com and the sysVoid archive key scoped to that source. The existing HTTPS redirect to sysvoid.com/updates works with APT. The published archive still uses the historical Origin field "sysVoid OS", which automatic updates match along with the exact site.

The public key fingerprint is 76B2 07E7 222E FDC2 B70B 3185 6B31 83B7 7E13 85D3. Keep signing material outside this repository. Renew signed metadata before its Valid-Until date, even when no packages change.

## Release procedure

1. Build a newer version of the affected wildos-* or prism-* package with a +prism revision. Keep the same package IDs so dpkg updates in place. Rebuild the private runtime and plugins together for KDE, Qt or private library updates.
2. Test the package set in an isolated VM. Check apt-get check, dpkg --audit, a simulated upgrade, a full reboot and sign-in. Test real GPUs before a general release.
3. Publish packages and signed APT metadata to beta first, using the existing sysVoid archive publisher. Verify a beta installation before promoting identical artifacts to stable. Publishing source to GitHub alone does not update installed computers.
4. The helper below checks the two signed indexes and tests APT precedence with a synthetic package. It never installs the fixture. Run from the project root with the local Debian builder and curl.

```sh
mkdir -p out
for suite in stable beta; do
    case "$suite" in
        stable) index=InRelease; list=sysvoid-packages ;;
        beta) index=BetaRelease; list=beta-packages ;;
    esac
    url=https://updates.sysvoid.com/dists/$suite
    curl --proto '=https' --proto-redir '=https' -fsSL "$url/InRelease" -o "out/$index"
    curl --proto '=https' --proto-redir '=https' -fsSL "$url/main/binary-amd64/Packages" -o "out/$list"
done
docker run --rm --network none -v "$PWD:/src:ro" -v "$PWD/out:/out:ro" wildos-builder bash /src/tools/test-prism-updates.sh
```

The initial archive has legacy +sysvoid versions. A negative pin blocks them. Installed versions remain candidates and upgrades cannot silently downgrade them. Debian updates including security fixes continue using Debian's signatures. Vendor apps, Flatpaks, optional drivers and Windows software have separate sources. The retired Wild OS app source is empty. The optional release notes path is /notes.json. A signed reset image would need to be published under /prism/latest/ as prism-os-amd64.iso with the associated checksums and signatures. These optional files are not included in the APT feed.

## Build inputs

The preview adds the 22 packages recorded in build/prism-next/updates.sha256. Use APT's download-only upgrade against the staged Debian base with its package status, archive keys, sources and preferences. Save those exact files in out/prism-upgrades. The refresh step verifies hashes before adding them to the offline package set. Recheck the upgrade plan and refresh the lock file when the available versions change.
