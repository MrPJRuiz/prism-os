#!/bin/bash
# Run as the live desktop user in the offline native test VM.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
test "$(xdg-settings get default-web-browser)" = chromium.desktop
test "$(xdg-mime query default text/plain)" = org.kde.kwrite.desktop
test "$(xdg-mime query default application/pdf)" = org.prismos.pdf.desktop
test "$(xdg-mime query default video/mp4)" = org.prismos.videos.desktop
for app in chromium prismos-taskmanager prismos-screenshot prismos-capture kate kwrite gwenview okular keepassxc prismos-remote prismos-videos; do
    test -x "/usr/bin/$app"
done
printf 'Prism migration test\n' >sample.txt
7z a sample.7z sample.txt >/dev/null
7z t sample.7z >/dev/null
soffice -env:UserInstallation="file://$work/profile" --headless --convert-to pdf sample.txt
pdftotext sample.pdf - | grep -F 'Prism migration test'
printf 'one,two\n1,2\n' >sheet.csv
soffice -env:UserInstallation="file://$work/profile" --headless --convert-to xlsx sheet.csv
test -s sheet.xlsx
for launcher in write tables slides; do
    test -x "/usr/bin/prismos-$launcher"
done
python3 - <<'PY'
from pathlib import Path
from xml.etree import ElementTree
from zipfile import ZipFile

office = Path('/usr/lib/libreoffice')
for suffix in ['', '-write', '-tables', '-slides', '-menus']:
    ElementTree.parse(office / f'share/registry/prismos{suffix}.xcd')
for theme in ('prismos_svg', 'prismos_dark_svg'):
    with ZipFile(office / f'share/config/images_{theme}.zip') as icons:
        assert icons.testzip() is None
        for action in ('Back', 'Next', 'Pen', 'Pointer', 'Black', 'End'):
            ElementTree.fromstring(icons.read(f'sd/res/presenterscreen-PrismOS{action}.svg'))
assert (office / 'program/prismos/intro.png').stat().st_size > 0
PY
cp /usr/share/prismos-office/templates/slides/event.otp slides.otp
convert_office() {
    timeout 45 soffice -env:UserInstallation="file://$work/profile" --headless --convert-to "$@"
}
convert_office 'pptx:Impress MS PowerPoint 2007 XML' slides.otp
convert_office 'docx:Office Open XML Text' sample.txt
convert_office odt sample.docx
convert_office ods sheet.xlsx
convert_office odp slides.pptx
python3 - <<'PY'
from zipfile import ZipFile
for filename, expected in [('sample.odt', b'Prism migration test'), ('sheet.ods', b'two'),
                           ('slides.odp', b'Summer fair')]:
    with ZipFile(filename) as archive:
        assert expected in archive.read('content.xml'), filename
PY
ffmpeg -v error -f lavfi -i testsrc2=size=320x180:rate=24 -f lavfi -i sine=frequency=440 \
    -t 1 -c:v libx264 -c:a aac clip.mp4
ffmpeg -v error -xerror -i clip.mp4 -f null -
test "$(ffprobe -v error -show_entries stream=codec_name -of csv=p=0 clip.mp4)" = $'h264\naac'
echo "PASS default apps, archive, Prism Office assets, PDF, document, spreadsheet, slides and media"
