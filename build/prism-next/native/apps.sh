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
ffmpeg -v error -f lavfi -i testsrc2=size=320x180:rate=24 -f lavfi -i sine=frequency=440 \
    -t 1 -c:v libx264 -c:a aac clip.mp4
ffmpeg -v error -xerror -i clip.mp4 -f null -
test "$(ffprobe -v error -show_entries stream=codec_name -of csv=p=0 clip.mp4)" = $'h264\naac'
echo "PASS default applications, archive, PDF, spreadsheet and media checks"
