#!/bin/bash
# Build in a disposable trixie builder with Debian source indexes enabled.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get -y --no-install-recommends build-dep krdp
apt-get source krdp
cd krdp-*/
# Installing the sign-in panel must not start sharing the desktop.
cat >>debian/rules <<'RULES'

override_dh_installsystemduser:
	dh_installsystemduser --no-enable

override_dh_install:
	dh_install
	set -e; plugin=usr/lib/x86_64-linux-gnu/qt6/plugins/plasma/kcms/systemsettings/kcm_krdpserver.so; \
	test -f debian/krdp/$$plugin; \
	mkdir -p debian/krdp/opt/prism68/lib/qt6/plugins/plasma/kcms/systemsettings; \
	cp debian/krdp/$$plugin debian/krdp/opt/prism68/lib/qt6/plugins/plasma/kcms/systemsettings/
RULES
v=$(dpkg-parsechangelog -SVersion)
{
    printf 'krdp (%s+prismos1) trixie; urgency=medium\n\n  * Expose the KCM to both desktops and keep sharing opt-in.\n\n -- Prism OS Developers <updates@sysvoid.com>  %s\n\n' "$v" "$(date -R)"
    cat debian/changelog
} >debian/changelog.new
mv debian/changelog.new debian/changelog
DEB_BUILD_OPTIONS="parallel=${BUILD_THREADS:-4}" dpkg-buildpackage -us -uc -b
