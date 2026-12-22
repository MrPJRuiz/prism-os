#!/bin/bash
# Run with the Qt Quick Test runner and imports of the target Plasma session.
# Pass --private for the Prism 6.8 clock patch.
set -euo pipefail
cd "$(dirname "$0")/.."
ui=prismos-branding/files/plasmoids/org.prismos.clock/contents/ui
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cp packages/"$ui"/{*.qml,*.js,qmldir} tools/tst_PrismNotifications.qml "$work/"
if [[ ${1:-} == --private ]]; then
    awk -v file="a/$ui/main.qml" '/^diff --git / { selected = ($3 == file) } selected' build/prism-next/shell.patch |
        patch --batch --fuzz=0 "$work/main.qml"
fi
# Use the actual model handlers without starting plasmashell or launching
# applications. QtTest supplies the notification model and records the calls.
{
    cat <<'QML'
import QtQuick
import org.kde.notificationmanager as NotificationManager
import "NotificationTargets.js" as Targets
QtObject {
    id: clock
    property bool expanded: true
    property string destination: ""
    function openSettings(page) { destination = page }
    function openApp(entry, path) { destination = entry }
QML
    sed -n '/^    function invokeDefault(/,/^    }$/p; /^    function invokeAction(/,/^    }$/p' "$work/main.qml"
    echo '}'
} > "$work/Dispatch.qml"
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
"${QMLTESTRUNNER:-/usr/lib/qt6/bin/qmltestrunner}" -input "$work"
