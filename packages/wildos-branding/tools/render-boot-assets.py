#!/usr/bin/env python3
"""Render sysVoid mascot and unlock frames. Usage: render-boot-assets.py DEST HANDOFF"""
import atexit
import concurrent.futures
from boot_mascot import artwork
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
PKG = os.path.dirname(HERE)
# Albert Sans is not in Debian, so rsvg finds the copy wildos-branding ships
# through a font configuration of its own.
FONTS = os.path.join(PKG, "files", "fonts", "albert-sans")
_fontconf = tempfile.NamedTemporaryFile("w", suffix=".conf", delete=False)
_fontconf.write('<?xml version="1.0"?>\n<fontconfig><include ignore_missing="yes">/etc/fonts/fonts.conf</include>'
                f"<dir>{FONTS}</dir></fontconfig>\n")
_fontconf.close()
atexit.register(os.unlink, _fontconf.name)
os.environ["FONTCONFIG_FILE"] = _fontconf.name

SCALES = (0.8, 1.0, 1.2, 1.6, 2.0, 2.4)

# Albert Sans's ascender and descender give CSS "normal" line height of
# 1.2em, with the baseline 0.95em below the top of the line box.
LINE = 1.2
ASC = 0.95
# Albert Sans is set a touch tighter than drawn, as Style.tracking.
TRACKING = -0.006

INK = "#ffffff"
LABEL = "rgba(255,255,255,0.85)"
MUTED = "rgba(255,255,255,0.786)"
ACCENT = "#8fb4ff"
ON_ACCENT = "#0f1530"

TILE_CANVAS = (-45, -200, 90, 90)
NAME_CANVAS = (-100, -95, 200, 30)
PROMPT_CANVAS = (-200, -35, 400, 25)
FIELD_CANVAS = (-160, 0, 320, 50)
BULLET_CANVAS = (0, 0, 10, 15)
HINT_CANVAS = (-200, 70, 400, 20)
CAPS_CANVAS = (-200, 95, 400, 20)

def svg_doc(canvas, scale, body, defs=""):
    x, y, w, h = canvas
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{round(w * scale)}" '
            f'height="{round(h * scale)}" viewBox="{x} {y} {w} {h}"><defs>{defs}</defs>{body}</svg>')


def rsvg(svg, path):
    with tempfile.NamedTemporaryFile("w", suffix=".svg", delete=False, encoding="utf-8") as f:
        f.write(svg)
        src = f.name
    try:
        subprocess.run(["rsvg-convert", "-o", path, src], check=True)
    finally:
        os.unlink(src)


def text_el(text, size, weight, fill, top, tracking=0.0, anchor="middle", x=0.0):
    """Text laid out like a CSS block: a line box from `top`, centred on x.

    rsvg centres glyphs plus the spacing between them, CSS also counts the
    spacing after the last glyph, so the run sits half a gap to the left.
    """
    spacing = (tracking + TRACKING) * size
    base = top + size * ASC + (round(size * LINE) - size * LINE) / 2
    if anchor == "middle":
        x -= spacing / 2
    attr = f' letter-spacing="{spacing:.3f}"' if spacing else ""
    return (f'<text x="{x:.3f}" y="{base:.3f}" font-family="Albert Sans" font-size="{size}" '
            f'font-weight="{weight}" fill="{fill}" text-anchor="{anchor}"{attr}>{text}</text>')


def jobs_for_scale(scale, dest):
    out = os.path.join(dest, f"s{round(scale * 100):03d}")
    os.makedirs(out, exist_ok=True)
    jobs = []

    def add(name, canvas, body, defs=""):
        jobs.append((svg_doc(canvas, scale, body, defs), os.path.join(out, name + ".png")))

    # Four seconds at 15 fps. Render natively at each display scale.
    for k in range(60):
        add(f"mascot-{k:02d}", (0, 0, 400, 320), artwork(k / 15))
    add("word", (-150, 45, 300, 45), text_el("sysVoid OS", 30, 480, INK, 50, 0.02))
    add("status-i", (-100, 100, 200, 25), text_el("Starting securely", 14, 400, LABEL, 105))
    add("tile", TILE_CANVAS, '<g transform="translate(-45 -192) scale(.225)">' + artwork(0) + '</g>')
    add("name", NAME_CANVAS, text_el("sysVoid OS", 22, 550, INK, -94, -0.02))
    add("prompt", PROMPT_CANVAS, text_el("Enter your disk password to start", 14, 400, LABEL, -31))
    add("prompt-retry", PROMPT_CANVAS,
        text_el("That password did not work. Try again.", 14, 400, LABEL, -31))
    # The other ways in that Protect this PC sets up (wildos.script picks one
    # from the words systemd-cryptsetup asks with).
    add("prompt-pin", PROMPT_CANVAS, text_el("Enter your PIN to start", 14, 400, LABEL, -31))
    add("prompt-pin-retry", PROMPT_CANVAS,
        text_el("That PIN did not work. Try again.", 14, 400, LABEL, -31))
    add("prompt-key", PROMPT_CANVAS, text_el("Enter your security key's PIN", 14, 400, LABEL, -31))
    add("prompt-key-retry", PROMPT_CANVAS,
        text_el("That PIN did not work. Try again.", 14, 400, LABEL, -31))
    add("prompt-touch", PROMPT_CANVAS, text_el("Touch your security key", 14, 400, LABEL, -31))
    add("prompt-lockdown", PROMPT_CANVAS, text_el("Enter your lockdown password", 14, 400, LABEL, -31))
    add("prompt-lockdown-retry", PROMPT_CANVAS,
        text_el("That password did not work. Try again.", 14, 400, LABEL, -31))
    add("field", FIELD_CANVAS,
        '<rect x="-159.5" y="4.5" width="319" height="45" rx="22.5" '
        'fill="#ffffff" fill-opacity="0.07" stroke="#ffffff" stroke-opacity="0.18"/>'
        f'<circle cx="136" cy="27" r="18" fill="{ACCENT}"/>'
        '<g transform="translate(128 19) scale(0.6667)" fill="none" '
        f'stroke="{ON_ACCENT}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round">'
        '<path d="M5 12h14M13 6l6 6-6 6"/></g>')
    add("bullet", BULLET_CANVAS, '<circle cx="5" cy="7" r="3" fill="#ffffff"/>')

    hint = "Your files are encrypted until this is entered"
    row = 14 + 8 + text_width(hint, 12, 400)
    x0 = -row / 2
    add("hint", HINT_CANVAS,
        f'<g transform="translate({x0:.3f} {74 + (round(12 * LINE) - 14) / 2:.3f}) scale({14 / 24})" '
        f'fill="none" stroke="{ACCENT}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">'
        '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/></g>'
        + text_el(hint, 12, 400, MUTED, 74, anchor="start", x=x0 + 22))
    add("caps", CAPS_CANVAS, text_el("Caps Lock is on", 12, 400, MUTED, 98))
    return jobs


_widths = {}


def text_width(text, size, weight):
    """Advance width of a run, from where rsvg centres it."""
    key = (text, size, weight)
    if key not in _widths:
        doc = svg_doc((-400, 0, 800, 40), 1, '<rect x="-400" width="800" height="40" fill="#000"/>'
                      + text_el(text, size, weight, "#fff", 5))
        with tempfile.TemporaryDirectory() as d:
            png = os.path.join(d, "m.png")
            rsvg(doc, png)
            left = int(subprocess.run(["convert", png, "-trim", "-format", "%X", "info:"],
                                      check=True, capture_output=True, text=True).stdout.lstrip("+"))
        _widths[key] = 2 * (400 - left)
    return _widths[key]


def handoff_jobs_for_scale(scale, dest):
    """Frames only the sign-in screen and the session splash play. The
    finish needs none of its own, so the folders stay empty."""
    os.makedirs(os.path.join(dest, f"s{round(scale * 100):03d}"), exist_ok=True)
    return []


def main():
    if len(sys.argv) != 3:
        print(__doc__, file=sys.stderr)
        return 2
    dest, handoff = sys.argv[1], sys.argv[2]
    jobs = []
    for scale in SCALES:
        jobs += jobs_for_scale(scale, dest)
        jobs += handoff_jobs_for_scale(scale, handoff)
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count() or 2) as pool:
        for future in [pool.submit(rsvg, svg, path) for svg, path in jobs]:
            future.result()
    print(f"{len(jobs)} boot frames written to {dest}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
