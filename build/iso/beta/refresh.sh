#!/bin/bash
set -euo pipefail
# Run in an isolated builder with /src mounted read-only and a fresh
# extraction of the RC6 Beta desktop in ./root. Never alter APT suites.
here=$(cd "$(dirname "$0")" && pwd)
grep -qx 'Suites: beta' root/etc/apt/sources.list.d/prismos.sources
sha256sum -c "$here/boot-stack.sha256"
for pkg in dl/*.deb pool/*.deb ply/*.deb; do
    grep -Fqx "  $pkg" <(cut -c65- "$here/boot-stack.sha256") || exit 1
done
for name in plymouth plymouth-label; do
 dpkg-deb -R ply/${name}_*.deb "ply/$name"
 sed -i '/^Conflicts: console-common$/d;s/^Version: .*/&+prismos1/;s/plymouth (= \([^)]*\))/plymouth (= \1+prismos1)/' "ply/$name/DEBIAN/control"
 dpkg-deb -b "ply/$name" dl/
done
cp ply/libplymouth*.deb dl/
mount --bind /dev root/dev
mount -t proc proc root/proc
mount -t sysfs -o ro sys root/sys
mount -t tmpfs tmpfs root/run
mkdir root/run/debs
mount -o bind,ro dl root/run/debs
printf '#!/bin/sh\nexit 101\n' >root/usr/sbin/policy-rc.d
chmod 755 root/usr/sbin/policy-rc.d
echo 'hostonly="no"' >root/etc/dracut.conf.d/zz-build.conf
cat >root/run/upgrade <<'UP'
set -e
export DEBIAN_FRONTEND=noninteractive LC_ALL=C
apt-get -o Dpkg::Options::=--force-confold -o Dpkg::Use-Pty=0 -y --no-install-recommends -o Acquire::Retries=0 install /run/debs/*.deb dracut-live- linux-image-7.3.4+deb13-amd64- linux-modules-7.3.4+deb13-amd64- linux-base-7.3.4+deb13-amd64-
UP
sed -i '/add_dracutmodules.*overlay-root/d' root/etc/dracut.conf.d/30-grub-live.conf
chroot root bash /run/upgrade
for component in welcome setup; do
    cmake -S "/src/packages/prismos-$component" -B "$component" -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=Release
    cmake --build "$component" -j8 --target "prismos-${component/setup/setup-helper}"
done
bash "$here/stage.sh"
bash "$here/squash.sh"
