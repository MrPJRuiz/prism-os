#!/bin/bash
# From the checkout, pass the built wildos-ui .deb. Run the actual installer
# QML in Qt Quick Test with a stand-in for the Calamares storage API.
set -eu
ui=$(realpath "$1")
docker run --rm -i --network none -v "$PWD:/src:ro" -v "$ui:/ui.deb:ro" wildos-builder bash -es <<'CONTAINER'
set -eu
dpkg-deb -x /ui.deb /tmp/ui
mkdir /tmp/prism-tests
cd /tmp/prism-tests
dir=/src/packages/wildos-installer/files/calamares/branding/wildos
cp "$dir"/W*.qml /src/tools/prism-tests/tst_*.qml /src/packages/wildos-shell/wallpaper/plasma-image/PrismScene.js .
sed -e '/^import io.calamares/d' -e '/^import WildOS.Installer/d' \
    -e 's/Installer\./installerStub./g;s/Global\./globalStub./g' \
    -e '/^    id: page/a\    property alias passInput: password.text\n    property alias confirmInput: confirm.text' \
    "$dir/encryption.qml" >Encryption.qml
export QML_IMPORT_PATH=/tmp/ui/usr/lib/x86_64-linux-gnu/qt6/qml
export LANG=C.UTF-8 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
/usr/lib/qt6/bin/qmltestrunner -input .
CONTAINER