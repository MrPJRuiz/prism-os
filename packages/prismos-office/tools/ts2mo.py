#!/usr/bin/env python3
"""Turns one context of a Qt .ts file into a gettext .mo for LibreOffice.

    tools/ts2mo.py i18n/prismos-office_nl.ts Ribbon out/prismosoffice.mo

The ribbons' .ui files name the "prismosoffice" domain, so LibreOffice looks
their words up in program/resource/<language>/LC_MESSAGES/prismosoffice.mo.
The words themselves are translated in the .ts files like the rest of Prism
OS (context Ribbon, listed for lupdate in lo/ribbon-strings.h). The .ui
strings carry no msgctxt, so neither do the entries here.
"""
import os
import struct
import sys
import xml.etree.ElementTree as ET


def translations(ts, context):
    out = {}
    for ctx in ET.parse(ts).getroot().iter("context"):
        if ctx.findtext("name") != context:
            continue
        for msg in ctx.iter("message"):
            tr = msg.find("translation")
            if tr is None or tr.get("type") in ("unfinished", "vanished", "obsolete") or not tr.text:
                continue
            out[msg.findtext("source")] = tr.text
    return out


def write_mo(entries, path):
    entries = dict(entries)
    entries[""] = "Content-Type: text/plain; charset=UTF-8\n"
    keys = sorted(entries)
    ids = [k.encode("utf-8") for k in keys]
    strs = [entries[k].encode("utf-8") for k in keys]
    n = len(keys)
    header = 7 * 4
    ids_table = header
    strs_table = ids_table + n * 8
    data = strs_table + n * 8
    offsets = []
    blob = b""
    for s in ids:
        offsets.append((len(s), data + len(blob)))
        blob += s + b"\0"
    str_offsets = []
    for s in strs:
        str_offsets.append((len(s), data + len(blob)))
        blob += s + b"\0"
    out = struct.pack("<7I", 0x950412DE, 0, n, ids_table, strs_table, 0, data)
    for length, offset in offsets + str_offsets:
        out += struct.pack("<2I", length, offset)
    out += blob
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "wb") as f:
        f.write(out)


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    write_mo(translations(sys.argv[1], sys.argv[2]), sys.argv[3])


if __name__ == "__main__":
    main()
