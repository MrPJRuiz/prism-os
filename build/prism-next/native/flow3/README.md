# Flow 3 update for installed RC6 systems

## Install

1. Back up your files and browser bookmarks. Open Settings → Updates,
   select Check now, install build 1704 on Beta or 1701 on Stable and restart.
2. At sign-in select Review or open Prism OS Update from Start. Keep
   internet access until the review opens. Enter your administrator
   password if prompted. Reserve 14 GiB on the Btrfs system drive and
   256 MiB in /boot.
3. Check the list. Older desktops replace Brave, Spectacle and Plasma
   System Monitor with Chromium, Prism Capture and Task Manager. Bookmarks
   do not transfer automatically. Cancel to keep your current desktop.
4. Accept the changes and select Schedule update. Save all work and
   restart. Keep AC power connected while the offline update creates a
   restore point, upgrades and restarts again.

The signed base package supplies the review program. APT downloads one
additional archive for the installed desktop. Native Plasma uses about
136 MB on Beta or 117 MB on Stable and older private Plasma installations use about 1.15 GB. The
archive is checked against the hashes in the signed package set. Avoid
installing other packages between review and restart. The update stops
if the inventory or plan changed. USB installer files and initial
enrollment are for new installations. Existing installations retain
their kernel, graphics drivers and enrollment.

The installed Settings version should end in +flow3+r1704 on Beta or +flow3+r1701 on Stable. The review
and result are separate. If the offline update fails, inspect
/var/lib/prismos-flow3/upgrade.log and the journal for prismos-flow3.service.
Use the **Before Prism Flow 3** restore point if recovery is needed.

## Release build

Use the isolated Linux builder with the verified Flow 3 staging tree in
/renew, the checkout in /src, and the archived 1691 build under /out.
In a clean /delivery, extract the 1691 transition package into old with
dpkg-deb -x. Check the locked release archives with release/verify-envelope.sh
and verify the extracted SHA256SUMS before creating the ok marker.
Rebuild prismos-installs in /tmp/ui-installs, Settings with PRISM_KSCREEN_COMPAT enabled, Files, UI, setup helper, Welcome and the ScreenSavers module at the paths in desktop.sh. Run desktop.sh, packages.py, bundle.sh and base.sh in that order with Python 3 and
Bash. Copy pool/prismos-flow3-*.deb to /out/beta-1701/build beside the
new base. Never publish individual transition libraries as system-wide
APT candidates. Keep the old Beta-only migration out of Stable.

Put the tested 1698 installer kernel in /out/beta-1698/linux.deb before
running base.sh. The optional prismos-kernel-payload package stages that
archive under /usr/share/prismos/kernel-payload/7.4.0-4/. It has no boot
hooks. The installer signs the OS kernel on the destination PC.

Use tools/prism-channel.ps1 with -Flow3 for build 1701. Stage using an
installed status file. Review the exact index and test both desktop
families before publication. Publish Beta first, verify signed APT
downloads, then stage and approve Stable only for an authorized Stable
release. Preserve the previous approved indexes for rollback.

## Steam library for Beta 1695

Use an isolated Debian sid main APT list with the Debian archive keyring to
download `libgpg-error0:i386=1.62-2` into `/out/beta-1695/`. Do not add sid
main to the installed system. The Settings package builder checks the file
digest and ships a read-only copy for systems with the older offline cache.
For fresh media, replace the older i386 archive in the offline repository
with that same verified file, regenerate Packages and Release with
apt-ftparchive and sign InRelease with the Prism archive key. Run an offline
Steam install test before publishing. The Steam client still needs internet
access to sign in and fetch games.

### Still Light Beta 1703

Run refresh1703.sh in an empty directory against the verified 1701 desktop archives and 1702 base. Supply the Still Light staging tree via PRISM_STILL_ROOT and the freshly built native prismos-settings via PRISM_SETTINGS_BIN. Verify both payloads, simulate the native and older plans and stage with -Flow3. Existing profiles keep their personal settings and photos. The default layout applies to new accounts.

### Still Light Beta 1704

Use an empty directory and set `PRISM_STILL_ROOT` to the verified unpacked
1703 Still Light Glass image root. Run `refresh1704.sh` against the signed
1703 archive. Verify the release hashes before extracting. Stage with
`tools/prism-channel.ps1 -Flow3`. The desktop bundles update the panel,
Start menu, Steam helper, recovery and reporting tools. They keep existing
kernel selection and personal panel preferences. The installer-only Steam
placeholder is intentionally outside the desktop package.
