# Prism OS build 1676

[Download Standard or Offline](https://updates.sysvoid.com/#preview) · [Read the Prism OS user guide](https://www.sysvoid.com/prism-os-guide/)

The **Prism OS guide** shortcut opens the sysVoid guide directly in
Chromium. You can use it as soon as the desktop appears. The guide is a
website, so connect to the internet first, even on the Offline edition.

![The desktop guide open in Chromium on the Standard edition](prism/guide-standard-1676.png)

Chromium 156.0.8078.159 replaces Brave in both images. Debian security
updates are enabled. If you use Speech Dispatcher with Chromium, you can
opt in by closing Chromium and running `PRISM_CHROMIUM_SPEECH=1 chromium`.
Chromium displays a warning when that experimental option is enabled.

## First sign-in

Gaming setup now uses a single panel. Select **Hide** to keep using the
desktop while setup continues. Offline tries Easy Anti-Cheat first. If the
download is unavailable, it continues with bundled Steam and Prism OS
Proton and retries Easy Anti-Cheat later.

![Gaming setup on the Offline edition without a network connection](prism/gaming-offline-1676.png)

## Fresh installation checks

We tested revision `9882e78d` using two UEFI QEMU/KVM guests with four
virtual CPUs, 5 GiB RAM and a blank 70 GiB disk each. Standard had a
network connection. Offline started with the network link down.

On both systems, `xdg-settings get default-web-browser` returned
`chromium.desktop` before Chromium had a running process or a Default
profile. We opened the guide from the desktop as the first browser launch.
Both guests loaded the sysVoid page without a browser chooser, default
browser prompt or unsupported flag banner.

Offline finished Steam and Proton while disconnected. We reconnected
the guest to open the guide and confirmed that the Easy Anti-Cheat
pending marker cleared. Both guests had Steam Launcher 1.0.0.87 installed.
These tests cover setup and the shortcut. We did not sign into Steam or
test individual games.

![First browser launch on the reconnected Offline edition](prism/guide-offline-1676.png)
