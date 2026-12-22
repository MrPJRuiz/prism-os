# Beta follow-up to RC6

## Remote Desktop

Open **Settings → Firewall → Remote Desktop → Who can sign in**.
Use a trusted network, add a dedicated Remote Desktop account and approve
the KDE screen-sharing prompt locally when it appears. The server shares a
running graphical session. It does not provide access to the boot selector
or sign-in screen. Keep sharing disabled when you do not need it.

Beta packages KRdp 6.3.5 with its account panel in both Qt plugin paths.
Installing the package does not enable the server. Prism Remote 0.1.27
advertises AVC420 for KRdp. Windows Mode retains its lossless settings.
Settings verification now requires the actual KRdp QML page to load.

## Upstream changes reviewed after RC6

- 9948a104 — Rebuilt Debian Flatpak with a retry for transient rename
  failures. The launch test exercises concurrent file renames.
- cccce021 — Show the network policy affecting device pairing. A pairing
  request does not change firewall rules.
- a19f65c8 — Require opt-in for clipboard sharing on new links and preserve
  saved preferences. Recheck permission before sending. Exclude marked
  secrets and file transfers from shared clipboard history.
- acbadffd — Keep container storage out of restore points. On Btrfs,
  provision empty Docker, containerd and Podman stores separately. Do not
  migrate existing nonempty stores automatically. Back up container data
  independently of OS restore points.
- 0a23d60a, 9a87308e and 9aee76bb — Retain Prism's password requirement.
  The upstream passwordless account flow and its related guards were
  reviewed together and left out.

## Verification scope

The networked Beta live USB VM and development PC ran page-load checks in
both Settings runtimes, firewall tests, Flatpak launch races, clipboard
checks and recovery tests. Recovery tests use temporary data with simulated
mounts. Device-link integration tests use isolated peers.

For a repeatable video check, use an isolated KWin Wayland desktop with
render access and PipeWire. Bind KRdp only to loopback with temporary
credentials and a test certificate. Select direct Plasma capture with
`--plasma --monitor 0` for this test only. Connect Prism Remote and verify
encoded frames and increasing transmitted bytes. A successful sign-in alone
does not establish that capture works. Close both ends and confirm there is
no listener. The shipped service keeps KDE's normal portal consent flow.

The direct capture test sent video on both systems. A separate check reached
the portal permission request. A second-device connection through the signed-in
desktop's normal consent dialog remains unverified.
