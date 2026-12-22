#!/usr/bin/env python3
"""Goes through the installer's pages in a language and looks for English left
over and for text that does not fit.

  check-pages.py <language> <folder for screenshots>
  check-pages.py en_GB:<language> <folder>
                                    starts in the first, gets as far as the
                                    disk, and changes language on page one
  check-pages.py pseudo <folder>    every text half as long again, and marked,
                                    so one that skips translation stands out

Runs inside the container run-check.sh sets up: the real, patched Calamares
under Xvfb, with a made-up disk that has Windows on it. It never presses
Install; the pages after that are brought up on their own.
"""
import json
import os
import re
import socket
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

PKG = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# What stays the same in every language: names, numbers, units of nothing.
SAME = re.compile(r'^(Prism OS|Windows|Windows \(C:\)|PrismOS|[\d\s.,:%/·•×+-]+|\d+\.|[A-Z]{1,5}|[\w.-]+/[\w.-]+)?$')


# The licence is only ever in English, languages are named in themselves, and
# layouts keep their English name in a language xkeyboard-config lacks.
ENGLISH_ANYWAY = ('1-licence-full', '1-language', '3-keyboard')


class Installer:
    def __init__(self, language):
        self.path = '/tmp/probe.sock'
        env = {**os.environ, 'QT_QPA_GENERIC_PLUGINS': 'prismosprobe', 'PRISMOS_PROBE': self.path,
               'LANG': (language if '_' in language else 'en_GB') + '.UTF-8', 'QT_QUICK_BACKEND': 'software',
               'QT_QPA_PLATFORM': 'xcb', 'LC_ALL': ''}
        self.log = open('/tmp/calamares.log', 'w')
        if os.path.exists(self.path):
            os.unlink(self.path)
        self.process = subprocess.Popen(['calamares', '-D6'], env=env, stdout=self.log, stderr=self.log)
        for _ in range(100):
            time.sleep(0.3)
            try:
                self.socket = socket.socket(socket.AF_UNIX)
                self.socket.connect(self.path)
                break
            except OSError:
                pass
        self.file = self.socket.makefile('rw', encoding='utf-8')
        for _ in range(100):
            time.sleep(0.5)
            if 'value' in self.ask(do='eval', page='calamares-navigation', js='ViewManager.currentStepIndex'):
                break
        time.sleep(4)

    def ask(self, **request):
        self.file.write(json.dumps(request) + '\n')
        self.file.flush()
        return json.loads(self.file.readline())

    def js(self, page, code):
        answer = self.ask(do='eval', page=page, js=code)
        if 'error' in answer:
            raise SystemExit(f'{page}: {code}: {answer["error"]}')
        return answer.get('value')


def english():
    """Our English texts as patterns, with the contexts that have them."""
    out = []
    for ctx in ET.parse(os.path.join(PKG, 'i18n', 'prismos-installer_fr.ts')).getroot().iter('context'):
        for msg in ctx.iter('message'):
            source, target = msg.findtext('source'), msg.findtext('translation') or ''
            if source != target and re.sub(r'%\w', '', source).strip(' ,()'):
                out.append(re.compile(re.sub(r'%(\w)', '.+', re.escape(source).replace(r'\%', '%')) + '$'))
    return out


def main(language, out):
    os.makedirs(out, exist_ok=True)
    pseudo = language == 'pseudo'
    start, _, language = language.rpartition(':')
    app = Installer('en_GB' if pseudo else start or language)
    sources = english()
    problems = 0
    seen = set()

    def look(name):
        nonlocal problems
        time.sleep(1.2)
        app.ask(do='shot', file=os.path.join(out, name + '.png'))
        for t in app.ask(do='texts')['texts']:
            plain = re.sub(r'<[^>]+>', '', t['text']).strip()
            wrong = list(t['wrong'])
            if pseudo and name in ENGLISH_ANYWAY and not wrong:
                continue
            if pseudo:
                if '\u27e6' not in plain and not SAME.match(plain):
                    wrong.append('not translated')
            elif not language.startswith('en') and any(p.match(plain) for p in sources):
                wrong.append('English')
            if wrong and (t['text'], *wrong) not in seen:
                seen.add((t['text'], *wrong))
                problems += 1
                print(f'{name:22} {t["where"]:28} {", ".join(wrong)}: {plain[:90]!r}')

    nav = 'calamares-navigation'
    step = 'ViewManager.currentStepIndex'

    def advance(to):
        for _ in range(8):
            if app.js(nav, step) >= to:
                return
            app.js(nav, 'ViewManager.next()')
            time.sleep(1)
        print(f'cannot reach step {to}, at {app.js(nav, step)}')

    if pseudo:
        app.ask(do='pseudo', on=True)
        # The widgets of the disk page read their texts on this event.
        app.js('licence', 'Language.pick("en_US")')
        app.ask(do='pseudo', on=True)

    if start:
        app.js('licence', 'Installer.licenceAccepted = true')
        advance(4)
        app.js(nav, 'ViewManager.back(), ViewManager.back(), ViewManager.back(), ViewManager.back()')
        time.sleep(1)
        app.js('licence', f'Language.pick("{language}")')

    look('1-licence')
    app.js('licence', 'languageWindow.open()')
    look('1-language')
    app.js('licence', 'languageWindow.close()')
    app.js('licence', 'licenceWindow.openAtWarranty()')
    look('1-licence-full')
    app.js('licence', 'licenceWindow.close()')
    app.js('licence', 'Installer.licenceAccepted = true')
    app.js(nav, 'ViewManager.next()')
    look('2-checks')
    for topic in ('general', 'choosing', 'bitlocker', 'faststartup', 'dirty', 'space', 'encryption'):
        app.js('calamares-sidebar', f'help.openOn("{topic}")')
        look(f'2-help-{topic}')
        app.js('calamares-sidebar', 'help.close()')
    advance(3)
    look('3-keyboard')
    lang = 'Global.value("localeConf")'
    print('installs with', app.js('welcomeq', f'{lang}.LANG + ", dates in " + {lang}.LC_TIME + ", " + Global.value("locationRegion")'
                                              ' + "/" + Global.value("locationZone")'),
          'and the keyboard', app.js('keyboardq', 'detectedKey + " " + detectedVariant'))
    advance(4)
    look('4-disk')
    app.ask(do='choose', last=True)
    time.sleep(1)
    app.js(nav, 'ViewManager.next()')
    look('4-disk-editor')
    app.js(nav, 'ViewManager.back()')
    time.sleep(1)
    app.ask(do='choose', last=False)
    look('4-disk-first')
    advance(5)
    look('5-encryption')
    app.ask(do='show', page='graphics')
    look('6-graphics')
    for page in ('encryption', 'summaryq'):
        app.ask(do='show', page=page)
        if page == 'summaryq':
            for mode, other in (('alongside', 'Windows'), ('erase', 'Windows'), ('manual', '')):
                app.js(page, f'plan = {{mode: "{mode}", other: "{other}", disk: "Samsung SSD 990 PRO 1TB", '
                             'diskSize: 1e12, otherSize: 4e11, prismosSize: 6e11, erase: ["Windows (C:)"]}')
                look(f'7-summary-{mode}')
    app.ask(do='show', page='show')
    app.js('show', 'onActivate()')
    look('8-install')
    app.ask(do='show', page='finishedq')
    app.js('finishedq', 'keptOther = true, keptWindows = true, keyAdded = true, keyAsked = true')
    look('9-finished')
    app.js('finishedq', 'choosingDrive = true')
    look('9-finished-drive')
    print(f'{language}: {problems} to look at, screenshots in {out}')
    app.process.terminate()


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(*sys.argv[1:])
