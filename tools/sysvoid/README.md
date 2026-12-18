# sysVoid hybrid updates

New installations from the signed sysvoid4 image use Settings → Updates. Stable and Beta follow matching suites on both servers. The two sysVoid suites initially contain the same packages. Debian security updates keep their own controls. The automatic system install option is opt-in.

## Updating sysvoid3

Use Settings → Updates → Check now. The base package updates only the original sysVoid URL. It keeps the channel, signature key and any custom mirror. Keep https://www.sysvoid.com/updates available for older clients. The package template keeps the original URL to avoid dpkg conflicts on Beta machines. The post-install script switches it on both fresh installs and upgrades.

## Upgrading a sysvoid2 desktop

Do this once on an installed sysVoid desktop before using its old updater. This is not a conversion procedure for stock WildOS, WSL or a live USB. Back up the system and use the NAS build folder for sysvoid4. In that folder run

```sh
sha256sum -c <<'SUM' && sudo dpkg -i ./wildos-base_0.1.34+sysvoid4_all.deb
2edff948184a11e131d01e36800706e7512feea1f07019a35c8e5509c74685ad  wildos-base_0.1.34+sysvoid4_all.deb
SUM
```

After the base package installs successfully, open Settings → Updates, select Stable, check for updates and install. This installs the new Settings and shell. If any WildOS packages have already replaced local builds, review apt-cache policy before proceeding. The sysVoid source never forces a downgrade.

## Package selection and signing

Starting with sysvoid4, the sysVoid source uses https://www.sysvoid.com/updates with a scoped Signed-By key. The fingerprint is 76B2 07E7 222E FDC2 B70B 3185 6B31 83B7 7E13 85D3. The key expires in December 2028. Rotate it in a signed base package well before that. The source is separate from the signed WildOS feed. Specific negative pins take precedence over WildOS's general priority 1001 for fork-owned names. The generator covers every binary declared in packages/*/debian/control, including packages not currently installed. Unmodified upstream dependencies still use the upstream policy, including its rollback behavior. An explicit administrator override can bypass normal APT selection.

Run `python3 tools/sysvoid/policy.py | sed '${/^$/d;}' > packages/wildos-base/files/apt/00-sysvoid.pref` after a binary name change. Ship the new policy in wildos-base before depending on a newly protected package. Keep the old names protected through any rename transition.

## Maintenance on the build PC

Set SYSVOID_WSL_DISTRO to the build distribution, SYSVOID_REPO to the Linux checkout path, SYSVOID_RELEASE_HOME to the Windows path of the local release metadata, and SYSVOID_DIST_TARGET to the destination dists directory. Keep environment values and signing material outside the repository.

The Windows scheduled task **sysVoid OS Update Staging** runs every six hours while PJ is signed in. Keep the builder, Docker and NAS available. Check Task Scheduler's last result, %LOCALAPPDATA%/sysVoid/maintenance.log and the WSL checkout's out/candidates/latest.log. The task runs the installed copy of maintenance.ps1. Copy changes to that file into %LOCALAPPDATA%/sysVoid after review. A failed check leaves installed systems on the last published feed.

Only the last approved metadata can be renewed. The 30-day validity is refreshed when less than 14 days remain. The task compares the signed index hashes to the approved baseline before updating the public Release files, with InRelease last. If the builder stays offline until expiration, clients reject the stale feed. Run the task when the PC returns. The encrypted signing key is in ~/.local/share/sysvoid-archive on the build host. The Windows user-bound passphrase is outside the repo. Back up the key and its unlock material separately using secure offline storage. No backup was made as part of setup.

## Reviewing and releasing upstream changes

1. Run `bash tools/sysvoid/check.sh` in the WSL checkout or wait for the task. It fetches wildorigins/wildos main. The local Git ref refs/sysvoid/approved records the release with its exact upstream commit as second parent. The task merges into a separate candidate tree. It never changes the working branch. Non-package changes, divergent histories, unexpected changelog edits or conflicts stop staging. Resolve them manually in a separate worktree.
2. Inspect out/candidates/*/changes.txt, review.txt, the build log and `git diff refs/sysvoid/approved refs/sysvoid/candidate`. READY-FOR-REVIEW indicates only that a network-isolated test build passed. Its disposable binaries are discarded. Review upstream source, dependency changes, branding and any newer local edits. Preserve all customizations before accepting a candidate. Never run privileged release builds from an unreviewed checkout.
3. Build the reviewed source with `./build-iso.sh --incremental`. Increase affected package versions for every change. Build from an empty output directory for a new release and never republish different bytes under an existing version. Reuse previously published bytes for unchanged versions. Run `bash tools/sysvoid/sign-image.sh out/NAME.iso` with the actual filename. Distribute only out/signed. The local recovery manifest must verify. Downloading replacement reset images stays disabled until a signed sysVoid recovery channel is provisioned.
4. Use `bash tools/sysvoid/archive.sh ../NEW-ARCHIVE beta` with a new directory. Run test-apt.sh and test-upgrade.sh only inside disposable Debian builder containers with networking disabled, the checkout at /src, the signed repository at /archive and the previous ISO's LiveOS/squashfs.img and dpkg status at /test/prev.img and /test/previous.status. The test scripts default to stable. Test both suites before promotion. Boot the signed image and test an in-place VM upgrade including Settings, recovery verification and the day/night transition.
5. After review, publish corresponding source and immutable pool files to the NAS WordPress updates directory first. Publish the channel's Packages and Packages.gz, Release.gpg, Release and finally InRelease. Keep older pool files for clients and rollback. Verify the public feed with APT. Update the channel's approved Release in ~/.local/share/sysvoid-release/approved and regenerate approved.sha256 there. Refresh the matching local dists metadata with the approved files. Schedule this between maintenance runs. Promote tested binaries by indexing the same pool bytes for stable. Never move the approved Git ref until the exact release tree has passed review. Preserve the upstream commit as its second parent.
6. For rollback, stop promotion and rebuild the last working source with higher versions. Test and publish that repair. Do not lower pins, turn off signature checking or silently replace packages. Restore a local restore point if the desktop cannot start.

GitHub is not a deployment target. The staging refs and build outputs are local to the WSL builder.
