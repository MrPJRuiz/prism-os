#!/usr/bin/env python3
"""Writes the pictures Prism OS Office shows in place of LibreOffice's own.

    tools/gen-brand.py      regenerate lo/brand/shell/*.svg and lo/brand/intro.png

LibreOffice draws its logo and artwork from program/shell/*.svg (About,
Start Center, the slide show's pause screen) and program/intro.png (its
start-up picture). The prismos-brand LibreOffice patch looks in
program/prismos first, where these are installed. intro.png needs
rsvg-convert (librsvg2-bin).
"""

import os
import re
import subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
OUT = os.path.join(ROOT, "lo", "brand")
MARK = os.path.join(ROOT, "..", "..", "branding", "logo", "start-logo.svg")

INK = "#151a2f"
INK_DARK = "#ffffff"
FONT = "Albert Sans, Noto Sans, sans-serif"


def inner(path):
    """An SVG file's contents without its outer element, and its viewBox."""
    s = open(path, encoding="utf-8").read()
    box = [float(v) for v in re.search(r'viewBox="([^"]+)"', s).group(1).split()]
    body = re.sub(r"^.*?<svg[^>]*>", "", s, flags=re.S)
    body = re.sub(r"</svg>\s*$", "", body)
    return body, box


def placed(path, x, y, size):
    """An SVG file's drawing scaled into a size by size square at x, y."""
    body, (bx, by, bw, bh) = inner(path)
    k = size / max(bw, bh)
    return f'<g transform="translate({x} {y}) scale({k:.5f}) translate({-bx} {-by})">{body}</g>'


def wordmark(ink):
    # The Prism OS mark, then the product name: the same proportions as
    # LibreOffice's own logo (about 5 to 1), which its dialogs are sized for.
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="600" height="120" viewBox="0 0 600 120">'
        + placed(MARK, 0, 6, 108)
        + f'<text x="124" y="80" font-family="{FONT}" font-size="60" font-weight="600" '
        f'letter-spacing="-0.5" fill="{ink}">Prism OS Office</text></svg>\n'
    )


def apps():
    # Write, Tables and Slides side by side.
    icons = [os.path.join(ROOT, "data", f"org.prismos.{a}.svg") for a in ("write", "tables", "slides")]
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="720" height="240" viewBox="0 0 720 240">'
        + "".join(placed(p, 12 + i * 240, 12, 216) for i, p in enumerate(icons))
        + "</svg>\n"
    )


def splash():
    # The size of LibreOffice's own start-up picture: its progress bar and
    # status text are placed for it (x 30, y 145 to 170, 385 wide), so that
    # strip stays clear.
    icons = "".join(
        placed(os.path.join(ROOT, "data", f"org.prismos.{a}.svg"), 432 + i * 68, 42, 64)
        for i, a in enumerate(("write", "tables", "slides"))
    )
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="644" height="199" viewBox="0 0 644 199">'
        '<rect width="644" height="199" fill="#ffffff"/>'
        + placed(MARK, 26, 40, 64)
        + f'<text x="100" y="86" font-family="{FONT}" font-size="36" font-weight="600" fill="{INK}">Prism OS Office</text>'
        + icons
        + "</svg>\n"
    )


def write(name, text):
    path = os.path.join(OUT, name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
    print(path)
    return path


def main():
    write("shell/logo.svg", wordmark(INK))
    write("shell/logo_inverted.svg", wordmark(INK_DARK))
    write("shell/logo-sc.svg", wordmark(INK))
    write("shell/logo-sc_inverted.svg", wordmark(INK_DARK))
    write("shell/about.svg", apps())
    src = write("intro.svg", splash())
    subprocess.run(["rsvg-convert", "-o", os.path.join(OUT, "intro.png"), src], check=True)


if __name__ == "__main__":
    main()
