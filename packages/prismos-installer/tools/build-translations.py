#!/usr/bin/env python3
"""Puts the translations that are not read by Qt where they belong:

  build-translations.py <i18n folder> <install-prismos.desktop> <output folder>

writes locale/<lang>/LC_MESSAGES/prismos-installer.mo for the Python jobs,
which Calamares runs with gettext, and a copy of the launcher with its
translated names. Run by the package build (plugin/CMakeLists.txt).
"""
import glob
import os
import struct
import sys
import xml.etree.ElementTree as ET


def translations(ts, wanted):
    for ctx in ET.parse(ts).getroot().iter('context'):
        if ctx.findtext('name') == wanted:
            for msg in ctx.iter('message'):
                tr = msg.find('translation')
                if tr is not None and tr.text and tr.get('type') is None:
                    yield msg.findtext('source'), tr.text


def write_mo(path, pairs):
    """gettext's compiled format, which msgfmt would need a .po file for."""
    pairs = sorted([('', 'Content-Type: text/plain; charset=UTF-8\n'), *pairs])
    keys = [k.encode() for k, _ in pairs]
    values = [v.encode() for _, v in pairs]
    n = len(pairs)
    offset = 28 + 16 * n
    tables, data = b'', b''
    for text in keys + values:
        tables += struct.pack('<II', len(text), offset + len(data))
        data += text + b'\0'
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'wb') as f:
        f.write(struct.pack('<7I', 0x950412de, 0, n, 28, 28 + 8 * n, 0, 0) + tables + data)


def main(i18n, launcher, out):
    names = {}
    for ts in sorted(glob.glob(os.path.join(i18n, 'prismos-installer_*.ts'))):
        lang = os.path.basename(ts)[len('prismos-installer_'):-len('.ts')]
        names[lang] = dict(translations(ts, 'install-prismos.desktop'))
        jobs = list(translations(ts, 'install-job'))
        if jobs:
            write_mo(os.path.join(out, 'locale', lang, 'LC_MESSAGES', 'prismos-installer.mo'), jobs)

    os.makedirs(os.path.join(out, 'locale'), exist_ok=True)
    with open(launcher, encoding='utf-8') as f, \
            open(os.path.join(out, os.path.basename(launcher)), 'w', encoding='utf-8', newline='\n') as o:
        for line in f:
            o.write(line)
            key, _, value = line.rstrip('\n').partition('=')
            if key in ('Name', 'GenericName', 'Comment', 'Keywords'):
                for lang, known in names.items():
                    if value in known:
                        o.write(f'{key}[{lang}]={known[value]}\n')


if __name__ == '__main__':
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    main(*sys.argv[1:])
