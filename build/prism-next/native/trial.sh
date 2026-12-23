#!/bin/bash
# Offline lab only. The destination must not exist. Run in a disposable builder.
set -euo pipefail
src=$(realpath "$(dirname "$0")/../../..")
fs=$(realpath "${1:?Beta squashfs}")
bundle=$(realpath "${2:?trusted package bundle}")
root=$(realpath -m "${3:?new scratch directory}")
test ! -e "$root"
test ! -e "$root.plan"
test ! -e "$root.updates.plan"
test ! -e "$root.qt6.plan"
for stage in refresh graphics office; do test ! -e "$root.$stage.plan"; done
here="$src/build/prism-next/native"
(cd "$bundle"; sha256sum --quiet -c SHA256SUMS; sha256sum --quiet -c "$src/build/prism-next/native/debian.sha256")
(cd "$bundle/updates"; sha256sum --quiet -c "$here/lean.sha256")
(cd "$bundle/refresh"; sha256sum --quiet -c SHA256SUMS)
mkdir "$root"
unsquashfs -no-progress -d "$root" "$fs" >/dev/null
grep -Fxq 'Suites: beta' "$root/etc/apt/sources.list.d/prismos.sources"
test ! -e "$root/usr/sbin/policy-rc.d"
mkdir "$root/tmp/native"
cp -r "$bundle"/{debs,updates,clients,qt6} "$root/tmp/native/"
target="$root/tmp/native/refresh"
mkdir "$target"
cp -r "$bundle/refresh"/{local,local.sha256,pool,graphics,office,clients} "$target/"
cp "$here/refresh"/{apply.sh,archives.sha256,local.list,remove.list,retire-drkonqi-links.sh} "$target/"
cp "$here/refresh/graphics"/{archives.sha256,local.list,remove.list} "$target/graphics/"
cp "$here/refresh/office/local.list" "$target/office/"
cp "$here"/{consolidate.sh,remove.list,retire-qt5.sh,qt5.list} "$root/tmp/native/"
cp "$src/tools/check-plasma63-retirement.py" "$root/tmp/native/"
unshare -mn bash -es -- "$root" <<'NS'
cd "$1"
mount -t proc proc proc
mount --rbind /dev dev
chroot . /bin/bash -es <<'GUEST'
cd /tmp/native
export DEBIAN_FRONTEND=noninteractive LC_ALL=C
sha256sum /etc/pam.d/kde{,-fingerprint} >pam.sha256
printf '#!/bin/sh\nexit 101\n' >/usr/sbin/policy-rc.d
chmod 755 /usr/sbin/policy-rc.d
trap 'rm -f /usr/sbin/policy-rc.d' EXIT
mkdir empty
opts=(--solver 3.0 -o Dir::Etc::sourcelist=/dev/null -o Dir::Etc::sourceparts=/tmp/native/empty
      -o Dir::Etc::preferencesparts=/tmp/native/empty -o Dir::State::lists=/tmp/native/empty
      -o Dpkg::Options::=--force-confold --no-install-recommends)
remove=(kwayland-integration libcolorcorrect6 libonnx1t64 libonnxruntime1.21 libplasma6
        libplasmaactivities6 libplasmaquick6 libprocesscore10 milou plasma5-integration prism-plasma68)
args=(./debs/*.deb "${remove[@]/%/-}")
apt-get "${opts[@]}" -s install "${args[@]}" >plan
diff -u <(printf '%s\n' "${remove[@]}" | sort) <(awk '/^Remv /{print $2}' plan | sort)
apt-get "${opts[@]}" -y install "${args[@]}"
dpkg --configure --pending
bash consolidate.sh
bash retire-qt5.sh
bash refresh/apply.sh
bash refresh/retire-drkonqi-links.sh
sha256sum -c pam.sha256
test -z "$(dpkg --audit)"
python3 check-plasma63-retirement.py --native
GUEST
NS
python3 "$here/check-qt6.py" "$root"
mv "$root/tmp/native/plan" "$root.plan"
mv "$root/tmp/native/updates.plan" "$root.updates.plan"
mv "$root/tmp/native/qt6.plan" "$root.qt6.plan"
mv "$target/refresh.plan" "$root.refresh.plan"
for stage in graphics office; do mv "$target/$stage/refresh.plan" "$root.$stage.plan"; done
rm -rf -- "$root/tmp/native"
