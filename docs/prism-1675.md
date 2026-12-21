# Prism OS build 1675

On a new installation, Prism sets up Easy Anti-Cheat for the first
administrator, installs Steam and then configures Prism OS Proton.
The progress window appears at first sign-in and can be hidden while
setup continues. If a step finishes before the desktop opens, it already
shows as ready.

![Standard installing Steam after Easy Anti-Cheat](prism/gaming-1675.png)

Standard needs an internet connection for gaming setup. Offline tries
Easy Anti-Cheat first. If Epic's installer cannot be downloaded, Prism
continues with the bundled Steam and Proton files and retries Epic's
download automatically. Steam still needs internet for initial client
updates, sign-in and game downloads.

![Offline showing the deferred download](prism/deferred-1675.png)

## Fresh installation tests

We installed both amd64 images from `51fe4232` on separate blank 70 GiB
virtual disks in QEMU/KVM with UEFI, four virtual CPUs and 5 GiB RAM each.
We rebooted from each disk and created a local account. The table shows
seconds since boot from the system and user journals, rounded to tenths.

| Event | Standard | Offline |
|---|---:|---:|
| First anti-cheat attempt | 50.9 | 50.9 |
| Anti-cheat ready or deferred | 51.4 ready | 53.9 deferred |
| Steam installation started | 52.9 | 54.9 |
| Steam ready | 104.6 | 67.1 |
| Proton setup started | 106.1 | 67.6 |
| Proton ready | 119.8 | 77.7 |
| Anti-cheat ready after reconnecting | Already ready | 119.0 |

The Offline guest had its network link down through Proton setup.
After we restored the link, Easy Anti-Cheat completed without manual
intervention. Both guests reported Steam Launcher 1.0.0.87 installed
and GE-Proton11-19 applied as the default. These checks cover first-install
setup. We did not sign in to Steam or test anti-cheat support in individual games.
