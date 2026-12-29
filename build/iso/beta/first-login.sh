#!/bin/bash
# Refresh the first-login helpers when reusing a clean RC6 desktop root.
set -euo pipefail
root=${1:?staging root}/usr
test -x "$root/libexec/prismos/graphics-driver-trial"
cd /src/packages
install -m755 prismos-settings/data/{graphics-driver-trial,settings-graphics-driver} \
    prismos-setup/data/prismos-setup-session prismos-proton/data/prism-after-desktop \
    "$root/libexec/prismos/"
for step in eac steam; do
    install -m644 prismos-proton/debian/prismos-proton.prism-first-$step.service \
        "$root/lib/systemd/system/prism-first-$step.service"
done
install -m644 prismos-proton/debian/prismos-proton.prism-first-proton.user.service \
    "$root/lib/systemd/user/prism-first-proton.service"
install -m644 prismos-proton/data/prism-gaming-progress.service "$root/lib/systemd/user/"
