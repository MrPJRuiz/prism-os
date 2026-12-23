#!/bin/bash
# Run inside the disposable image or from the dedicated offline upgrade unit.
set -euo pipefail
export LC_ALL=C DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l
cd "$(dirname "$(realpath "$0")")"
grep -Fxq 'Suites: beta' /etc/apt/sources.list.d/prismos.sources
case ${1:?image, review or offline} in
    image) test ! -d /run/systemd/system; test -x /usr/sbin/policy-rc.d ;;
    review|offline)
        test ! -e /usr/libexec/prismos-live/live-session
        if [[ $1 == offline ]]; then
            test "$(readlink /system-update)" = /var/lib/prismos-native
            # tmpfiles creates /run/sddm even during system-update.target.
            ! pgrep -x sddm >/dev/null || exit 1
            ! systemctl is-active --quiet display-manager.service || exit 1
        fi ;;
    *) exit 2 ;;
esac
test -z "$(dpkg --audit)"
sha256sum --quiet -c SHA256SUMS
dpkg-query -W -f='${db:Status-Status} ${Package} ${Version} ${Architecture}\n' | grep '^installed ' | sort >before
awk '{print $2; print $2 ":" $4}' before | sort -u >names
grep -Fxf names remove |sort >requested
mapfile -t del <requested
mkdir -p empty
args=()
for file in ./debs/*.deb; do
    pkg=${file##*/}; pkg=${pkg%%_*}
    case $pkg in
        prismos-live|calamares) [[ $1 == image ]] || continue ;;
        prismos-rdp|prismos-cooler|python3-crcmod|python3-hid|python3-smbus) grep -Fxq "$pkg" names || continue ;;
        libgpg-error0) if [[ $file == *_i386.deb ]] && ! grep -Fxq "$pkg:i386" names; then continue; fi ;;
    esac
    args+=("$file")
done
opts=(-o Dir::Etc::sourcelist=/dev/null -o Dir::Etc::sourceparts="$PWD/empty"
      -o Dir::Etc::preferencesparts="$PWD/empty" -o Dir::State::lists="$PWD/empty"
      -o Dpkg::Options::=--force-confold --solver 3.0 --no-install-recommends install)
apt-get -s "${opts[@]}" "${args[@]}" "${del[@]/%/-}" >plan
grep 'newly installed' plan
diff -u requested <(awk '/^Remv /{print $2}' plan | sort)
if grep -E 'DOWNGRADED|held packages will be changed|essential packages will be removed' plan; then exit 1; fi
if [[ $1 == review ]]; then
    cat requested
    sha256sum before plan >reviewed
    exit 0
fi
if [[ $1 == offline ]]; then
    sha256sum -c reviewed
    unlink /system-update
    /usr/libexec/prismos/restore-points create --label "Before native Plasma Beta" >restore-id
    test -s restore-id
fi
sha256sum /etc/pam.d/kde{,-fingerprint} >pam.sha256
apt-get -y "${opts[@]}" "${args[@]}" "${del[@]/%/-}"
dpkg --configure --pending
apt-get check
sha256sum -c pam.sha256
python3 check-installed.py before plan
bash retire-drkonqi-links.sh
registry=/etc/libreoffice/registry/main.xcd
default=/usr/lib/libreoffice/share/.registry/main.xcd
if ! cmp -s "$registry" "$default"; then
    echo "a2b502ba606366b1f8183f9ed7ab1abd4251f524b75259631f627c84f3e61a4a  $registry" | sha256sum -c -
    install -m644 "$default" "$registry"
fi
python3 check-plasma63-retirement.py --native
if [[ $1 == image ]]; then bash runtime-check.sh; else bash runtime-check.sh --installed; fi
echo 'Native Plasma transaction verified'
