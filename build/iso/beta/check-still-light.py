#!/usr/bin/env python3
"""Check the staged Still Light desktop on an unpacked Beta root."""
from configparser import ConfigParser
from pathlib import Path
import re
import hashlib
import struct
import sys
from xml.etree import ElementTree

root = Path(sys.argv[1]).resolve(strict=True)
share = root / "usr/share"
plasma = share / "plasma"


def require(ok, reason):
    if not ok:
        raise SystemExit(f"Still Light check failed for {reason}")


for phase in ("dawn", "day", "sunset", "night"):
    path = share / f"wallpapers/PrismIdle/{phase}-4K.png"
    with path.open("rb") as png:
        header = png.read(24)
    require(header.startswith(b"\x89PNG") and struct.unpack(">II", header[16:]) == (3840, 2160), path)

# A loose binary replacement would make the desktop authorization agent warn.
sums = (root / "var/lib/dpkg/info/prismos-settings.md5sums").read_text().splitlines()
for filename in ("usr/bin/prismos-settings", "usr/libexec/prismos/settings-firewall"):
    checksum = hashlib.md5((root / filename).read_bytes(), usedforsecurity=False).hexdigest()
    require(f"{checksum}  {filename}" in sums, filename)
portraits = (Path(__file__).resolve().parents[3] / "packages/prismos-branding/files/still-light/portraits")
icons = sorted(portraits.glob("*.svg"))
require(len(icons) == 12, "Still Light account pictures")
for svg in icons:
    name = "avatar-default.png" if svg.stem == "Prism" else f"avatars/{svg.stem}.png"
    png = share / "prismos" / name
    require(struct.unpack(">II", png.read_bytes()[16:24]) == (512, 512), png)
require((root / "etc/skel/.face.icon").read_bytes() ==
        (share / "prismos/avatar-default-256.png").read_bytes(), "new account picture")

config = ConfigParser()
config.read([root / "etc/xdg/prismosrc", root / "etc/skel/.config/prismosrc"])
require(config.getint("LockScreen", "Unit") == 2, "lock weather in Fahrenheit")
require('property int unit: 2' in (share / "prismos/lock-ui/LocalWeather.qml").read_text(), "login Fahrenheit")
bar = plasma / "plasmoids/org.prismos.topbar/contents/ui/bar/items/WeatherItem.qml"
require('weather.config.unit || "f"' in bar.read_text(), "top bar Fahrenheit")
edge = ConfigParser()
edge.read(root / "etc/xdg/prismosedgewidgetsrc")
require(edge["Widget][weather"]["Unit"] == "f", "desktop widget Fahrenheit")
require(config.getint("Clock", "Hours") == 12, "12-hour clock")
require('Qt.formatTime(clock.now, "h:mm AP")' in (share / "sddm/themes/prismos/Main.qml").read_text(), "sign-in clock")
require('UI.TimeFormat.shortFormat' in (share / "prismos/lock-ui/LockClock.qml").read_text(), "lock clock")
require(config["Taskbar"]["Style"] == "docked", "full width taskbar")
require(config["Theme"]["Mode"] == "time-of-day", "solar schedule")
require(config["ScreenSaver"]["Saver"] == "still-light", "screen saver")
module = root / "usr/lib/x86_64-linux-gnu/qt6/qml/PrismOS/ScreenSavers"
require("StillLightSaver" in (module / "qmldir").read_text(), "QML registration")
require((module / "libprismosscreensavers.so").is_file(), "screen saver plugin")

layout = (plasma / "look-and-feel/org.prismos.desktop/contents/layouts/org.kde.plasma.desktop-layout.js").read_text()
pins = re.findall(r'"applications:([^"]+)\.desktop"', layout)
require("showIcons" not in layout, "respect desktop icon visibility and the visible default")
require(len(set(pins)) == 5, "dock launcher list")
for name in pins:
    require((share / f"applications/{name}.desktop").is_file(), name)
start = ElementTree.parse(plasma / "plasmoids/org.prismos.start/contents/config/main.xml")
favorites = start.findtext(".//{*}entry[@name='favorites']/{*}default", "").split(",")
require(len(favorites) == len(set(favorites)) == 15, "three rows of five Start pins")
require(favorites[:5] == [name + ".desktop" for name in pins], "Start and taskbar order")
for desktop in favorites:
    require((share / "applications" / desktop).is_file(), desktop)
steam_entry = (share / "applications/steam.desktop").read_text().splitlines()
if any(line.startswith("Exec=/usr/libexec/prismos/prism-steam") for line in steam_entry):
    require("Exec=/usr/libexec/prismos/prism-steam --bootstrap" in steam_entry, "non-recursive Steam setup")
    require((root / "usr/libexec/prismos/prism-steam").stat().st_mode & 0o111, "Steam helper")
for size in (16, 24, 32, 48, 256):
    icon = share / f"icons/hicolor/{size}x{size}/apps/steam.png"
    require(icon.is_file() and icon.read_bytes().startswith(b"\x89PNG"), icon)
for name in ["start", "org.prismos.files", "chromium", "org.prismos.settings", "discord"]:
    icon = ElementTree.parse(share / f"prismos/still-light/{name}.svg")
    require(icon.getroot().get("viewBox") == "0 0 48 48", name)

require("LockUI.LocalWeather" in (share / "sddm/themes/prismos/Main.qml").read_text(), "weather")
require((root / "etc/systemd/system/graphical.target.wants/prism-lock-weather.service").is_symlink(), "weather service")
for state in ("prism-lock-weather/current.ini", "prism-idle/sun.ini"):
    require(not (root / "run" / state).exists(), "no test data in " + state)
if len(sys.argv) > 2:
    menu = Path(sys.argv[2]) / "boot/grub/themes/prismos"
    loading = share / "plymouth/themes/prism-live/loading.png"
    require(loading.read_bytes() == (menu / "background.png").read_bytes(), "USB handoff")
    picker = (share / "prismos-startup/selector.png").read_bytes()
    for stage in (root / "boot/grub/themes/prismos/background.png",
                  share / "plymouth/themes/prismos/v5/handoff.png"):
        require(stage.read_bytes() == picker, stage)
    require((share / "wallpapers/PrismCity/setup.png").read_bytes() ==
            (root / "etc/calamares/branding/prismos/refraction-light.png").read_bytes(), "setup")

print("Verified Still Light backgrounds, defaults, weather, screen saver and the Still Light taskbar.")
