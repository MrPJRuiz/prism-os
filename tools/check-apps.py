#!/usr/bin/env python3
"""Check Prism's default Start pins and MIME handlers before and after staging."""
import argparse
import configparser
import os
from pathlib import Path
import re
import shlex
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
PACKAGES = ROOT / "packages"
BRAND = PACKAGES / "prismos-branding/files"
EXTERNAL = {
    "chromium": "chromium",
    "libreoffice-calc": "prismos-tables",
    "libreoffice-impress": "prismos-slides",
    "libreoffice-writer": "prismos-write",
    "org.keepassxc.KeePassXC": "keepassxc",
    **{"org.kde." + name: name for name in ("kwrite", "okular", "kcalc", "kpat", "gwenview")},
}


def entries():
    xml = ET.parse(BRAND / "plasmoids/org.prismos.start/contents/config/main.xml")
    pins = xml.findtext(".//{*}entry[@name='favorites']/{*}default")
    if not pins:
        raise ValueError("Missing Start favorites")
    apps = {pin.strip() for pin in pins.split(",")}
    mime = configparser.ConfigParser(interpolation=None, strict=False)
    mime.read(BRAND / "xdg/mimeapps.list")
    for value in mime["Default Applications"].values():
        apps.update(name.strip() for name in value.split(";") if name.strip())
    return apps


def staged(root, path):
    # Resolve absolute symlinks against the image, never the build host.
    parts = []
    queue = path.split("/")
    links = 0
    while queue:
        part = queue.pop(0)
        if part in ("", "."):
            continue
        if part == "..":
            if parts:
                parts.pop()
            continue
        current = root.joinpath(*parts, part)
        if current.is_symlink():
            links += 1
            if links > 40:
                raise ValueError(f"Symlink loop in {path}")
            target = os.readlink(current)
            if target.startswith("/"):
                parts.clear()
            queue = target.split("/") + queue
        else:
            parts.append(part)
    return root.joinpath(*parts)


def check_image(root, app):
    path = staged(root, "usr/share/applications/" + app)
    desktop = configparser.ConfigParser(interpolation=None, strict=False)
    desktop.read(path)
    if not desktop.has_option("Desktop Entry", "Exec"):
        return f"missing launcher or Exec line: {app}"
    command = shlex.split(desktop["Desktop Entry"]["Exec"])
    if not command:
        return f"empty Exec line: {app}"
    for prefix in ("/usr/bin", "/usr/local/bin", "/bin", "/usr/games"):
        program = staged(root, os.path.join(prefix, command[0]))
        if program.is_file() and program.stat().st_mode & 0o111:
            return None
    return f"{app} needs executable {command[0]}"


def check_browser(directory):
    """Check first-login defaults before any browser has created a profile."""
    errors = []
    for filename, group, keys in (
        ("kdeglobals", "General", ["BrowserApplication"]),
        ("mimeapps.list", "Default Applications",
         ["x-scheme-handler/http", "x-scheme-handler/https", "text/html", "application/xhtml+xml"]),
    ):
        config = configparser.ConfigParser(interpolation=None, strict=False)
        config.read(directory / filename)
        for key in keys:
            if config.get(group, key, fallback="").split(";")[0] != "chromium.desktop":
                errors.append(f"{directory / filename}: expected Chromium for {key}")
    return errors


def check_guide(helper):
    # Both newly installed launchers and existing copies use this helper.
    with tempfile.TemporaryDirectory() as tmp:
        opener = Path(tmp) / "xdg-open"
        opener.write_text('#!/bin/sh\nprintf "%s\\n" "$@"\n')
        opener.chmod(0o755)
        for args in ([], ["getting-started/quick-guide/"]):
            result = subprocess.check_output(
                ["/bin/sh", helper, *args], text=True,
                env={"PATH": tmp + ":/usr/bin:/bin", "LANGUAGE": "es:en", "HOME": tmp})
            if result.strip() != "https://www.sysvoid.com/prism-os-guide/":
                return [f"{helper}: unexpected Prism guide URL {result!r}"]
    return []


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rootfs", type=Path)
    parser.add_argument("--packages", default="")
    args = parser.parse_args()
    apps = entries()
    providers = {f.name: f.relative_to(PACKAGES).parts[0] for f in PACKAGES.rglob("*.desktop")}
    contents = (PACKAGES / "prismos-desktop/debian/control").read_text()
    planned = set(re.findall(r"^ ([a-z0-9][a-z0-9.+-]*)", contents, re.M))
    planned.update(args.packages.split(","))
    installer = PACKAGES / "prismos-installer/files/calamares/modules/packages.conf"
    removed = set(re.findall(r"^\s+- (prismos-[\w-]+)\s*$", installer.read_text().split("- remove:")[-1], re.M))
    errors = check_browser(BRAND / "xdg")
    errors += check_guide(PACKAGES / "prismos-report/data/prismos-help")
    if args.rootfs:
        errors += check_browser(args.rootfs / "etc/xdg")
        errors += check_guide(args.rootfs / "usr/bin/prismos-help")
    for app in sorted(apps):
        provider = EXTERNAL.get(app.removesuffix(".desktop"), providers.get(app))
        if not app.endswith(".desktop") or not provider or provider not in planned or provider in removed:
            errors.append(f"No installed provider planned for {app} ({provider})")
        if args.rootfs:
            message = check_image(args.rootfs, app)
            if message:
                errors.append(message)
    if errors:
        raise SystemExit("\n".join(errors))
    print(f"Checked {len(apps)} Prism Start pins and default applications")


if __name__ == "__main__":
    main()
