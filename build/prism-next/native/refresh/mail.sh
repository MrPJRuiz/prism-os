#!/bin/bash
# Build in a fresh sid SDK with the trixie litehtml ABI and matching EDS headers.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
repo=$(realpath "$here/../../../..")
eds=$(realpath "${1:?rebuilt evolution-data-server packages}")
mkdir "${2:?new output directory}"
cd "$2"
export DEBIAN_FRONTEND=noninteractive QT_QPA_PLATFORM=offscreen
export DEB_BUILD_OPTIONS="noautodbgsym parallel=${JOBS:-8}"
apt-get download liblitehtml-dev=0.6-1.2+b2 liblitehtml0t64=0.6-1.2+b2 \
    libgumbo-dev=0.13.0+dfsg-2 libgumbo3=0.13.0+dfsg-2
sha256sum -c - <<'HASH'
194f089b83977d22174f9c307c6e72a3950962947c09edd5f6a8ea7f1796afb7  liblitehtml-dev_0.6-1.2+b2_amd64.deb
b895cc65e87eb8d91eea0db69231534ab0b5047abe4f31853551f9a8df467829  liblitehtml0t64_0.6-1.2+b2_amd64.deb
0296f6f9f36efc6d8517675eb90b1acbb4e8302ae77f21b188fb15503f200d59  libgumbo-dev_0.13.0+dfsg-2_amd64.deb
f73ff92392684e09904ef2271595f16766f6e3a859f96962aa670797606d3d58  libgumbo3_0.13.0+dfsg-2_amd64.deb
HASH
apt-get -y --no-install-recommends install \
    "$eds"/lib{camel,ebackend,ebook,ecal,edata-book,edata-cal,edataserver[-1]}*3.56.2*prismos2_amd64.deb \
    "$eds"/evolution-data-server-{common,core}_*.deb \
    "$eds"/gir1.2-{camel,ebackend,ebook,ecal,edatabook,edatacal,edataserver-}*3.56.2*deb \
    ./liblitehtml*deb ./libgumbo*deb libkf6sonnet-dev libkf6statusnotifieritem-dev qt6-svg-dev \
    libsqlite3-dev qt6-tools-dev qt6-l10n-tools qtkeychain-qt6-dev qt6-declarative-dev
cp -r "$repo/packages/prismos-mail" .
cd prismos-mail
find . -type f -exec chmod 0644 {} +
chmod 755 debian/rules
sed -i '1s/prism2)/prism2+native1)/' debian/changelog
# Qt 6.11 reserves the global QML print name. Leave the C++ invokables alone.
sed -i 's/function print()/function printMessage()/' qml/ReadingPane.qml
sed -i 's/readingPane\.print()/readingPane.printMessage()/g' qml/Main.qml
sed -i 's/pane\.print()/pane.printMessage()/g' qml/MessageWindow.qml
dpkg-buildpackage -us -uc -b
