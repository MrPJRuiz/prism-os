#!/bin/bash
# Called in a network-isolated scratch root by trial.sh.
set -euo pipefail
export LC_ALL=C
cd /tmp/native/refresh
grep -Fxq 'Suites: beta' /etc/apt/sources.list.d/prismos.sources
test ! -d /run/systemd/system
test -x /usr/sbin/policy-rc.d
test ! -e /opt/prism68
install_stage() (
cd "$1"
shopt -s nullglob
if [[ $1 == office ]]; then
    : >archives.sha256
    : >remove.list
else
    sha256sum --quiet -c archives.sha256
fi
sha256sum --quiet -c local.sha256
diff -u local.list <(printf '%s\n' local/*.deb | sort)
diff -u <(awk '{print $2}' archives.sha256 | sort) <(for deb in pool/*.deb; do echo "$deb"; done | sort)
opts=(-o Dir::Etc::sourcelist=/dev/null -o Dir::Etc::sourceparts=/tmp/native/empty
      -o Dir::Etc::preferencesparts=/tmp/native/empty -o Dir::State::lists=/tmp/native/empty
      -o Dpkg::Options::=--force-confold)
mapfile -t remove <remove.list
args=(--solver 3.0 --no-install-recommends install ./pool/*.deb ./local/*.deb "${remove[@]/%/-}")
if [[ $1 == graphics ]]; then
    rdp=../clients/prismos-rdp_0.1.51+plasma684.2_amd64.deb
    test -f "$rdp"
    if dpkg-query -W -f='${db:Status-Status}' prismos-rdp 2>/dev/null | grep -qx installed; then
        args+=("$rdp")
    fi
fi
apt-get "${opts[@]}" -s "${args[@]}" >refresh.plan
diff -u remove.list <(awk '/^Remv /{print $2}' refresh.plan | sort)
apt-get "${opts[@]}" -y "${args[@]}"
dpkg --configure --pending
apt-get "${opts[@]}" check
python3 - <<'PY'
import glob
import subprocess

def query(*args):
    return subprocess.check_output(args, text=True).strip()

for archive in sorted(glob.glob('local/*.deb') + glob.glob('pool/*.deb')):
    name, version, arch = query('dpkg-deb', '--show', '--showformat=${Package} ${Version} ${Architecture}', archive).split()
    key = name if arch == 'all' else f'{name}:{arch}'
    actual = query('dpkg-query', '-W', '-f=${db:Status-Status} ${Version}', key)
    if actual != f'installed {version}':
        raise SystemExit(f'{key} expected {version}, got {actual}')
PY
if [[ $1 == graphics ]]; then
    apt-get "${opts[@]}" -s --no-remove install "$rdp" >client.plan
fi
test -z "$(dpkg --audit)"
)
install_stage .
install_stage graphics
install_stage office
# ucf can retain the stock RC6 registry even after libreoffice-common upgrades.
# Accept only the reviewed base file or the matching package default.
registry=/etc/libreoffice/registry/main.xcd
default=/usr/lib/libreoffice/share/.registry/main.xcd
if ! cmp -s "$registry" "$default"; then
    echo "a2b502ba606366b1f8183f9ed7ab1abd4251f524b75259631f627c84f3e61a4a  $registry" | sha256sum --quiet -c -
    install -m 0644 "$default" "$registry"
fi
if cmp -s "$registry.ucf-dist" "$default"; then rm "$registry.ucf-dist"; fi
soffice --version | grep -F 'Prism OS Office 26.8.4.1 '
python3 -c 'import apt, apt_pkg, dbus, gi, numpy, yaml, sys; assert sys.version_info[:2] == (3, 14)'
python3.15 -c 'import sys; assert sys.version_info[:2] == (3, 15)'
for file in /usr/bin/{calamares,partitionmanager,prismos-remote,sddm,wireplumber,pipewire}; do
    ldd -r "$file" >link.log 2>&1
    if grep -E 'not found|undefined symbol|libicu[^ ]*\.so\.76' link.log; then exit 1; fi
done
