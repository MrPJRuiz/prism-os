# Native Plasma on RC6 Beta

**Archived build 1691 instructions.** For current Stable and Beta installations use [Settings and the Flow 3 review](../flow3/README.md). The old transition package is retired from the new indexes.

## Upgrade from an earlier RC6 Beta

Skip these steps on a fresh Beta 1691 installation. The regular update
installs the release notes. The desktop migration is a separate opt-in
because it removes applications. Back up files and browser data to another
drive first. Chromium, Prism Capture and Prism Task Manager replace Brave,
Spectacle and Plasma System Monitor. Bookmarks do not transfer automatically.

Use an installed RC6 Beta system with a Btrfs root, at least 12 GiB free
after downloading the package and over 192 MiB free in /boot. Keep AC power
connected. Run these commands in Terminal.

```sh
sudo apt update
sudo apt install prismos-native-transition
sudo prismos-native-upgrade review
```

Read the full removal list. If anything looks unexpected or the check
fails, stop. To discard an unscheduled review run
`sudo prismos-native-upgrade clear`. To accept the list, save your work and run

```sh
sudo prismos-native-upgrade schedule
```

Restart normally. The offline service checks the same package inventory
and plan, creates a restore point called **Before native Plasma Beta**,
then upgrades and restarts again. Leave power connected even if the display
is quiet. Confirm success with `sudo test -f /var/lib/prismos-native/complete && echo Verified`.
If it fails, keep /var/lib/prismos-native/upgrade.log and check
`journalctl -b -1 -u prismos-native-upgrade`. Use Prism recovery with the
pre-upgrade restore point if needed. After success, reclaim space with
`sudo prismos-native-upgrade clear` and `sudo apt remove prismos-native-transition`.

## Build and review

Use a disposable Linux builder with the checkout mounted at /src and the
output folder at /out. Build the [refresh packages](../refresh/README.md)
and run clients.sh in the matching SDK. Collect the exact archives in
/work/native-release/payload/debs using the package_arch.deb names in
archives.sha256. Include both architectures. Copy remove into payload
and run `sha256sum --quiet -c /src/build/prism-next/native/release/archives.sha256`
from there. Keep the installer package separate for the image.

For media, copy this verified payload and transaction.sh into a clean
RC6 Beta image root with the refresh scripts listed in bundle.sh and
tools/check-plasma63-retirement.py. Use archives.sha256 as SHA256SUMS.
Run transaction.sh image in the disposable chroot with proc and dev,
no network and a policy-rc.d returning 101. Install the matching installer,
remove staging files and policy, and separate usr/share/prism-offline into
extra. Follow build/offline/media.sh prepare and pack for standard beta,
signing the reset manifest between them. The package inventory must match
image.lock. Test both boot options before signing off.

For updates, pass `-NativePayload /work/native-release/payload` and
`-ReferenceStatus` pointing to the installed RC6 status file to
tools/prism-channel.ps1 with the Linux builder name. Run Build, then Stage.
Check that only the base and transition packages changed, verify the
offline migration in a disposable installed VM and review the Release
SHA-256 before Publish. Never promote this transition package to Stable.
