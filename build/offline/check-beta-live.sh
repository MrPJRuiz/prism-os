#!/bin/bash
# Post-reboot checks for the installed dual-kernel NVIDIA Beta test PC.
set -euo pipefail
cd -- "$(dirname -- "$0")"
python3 beta-refresh.py check beta-live.tsv
test -z "$(dpkg --audit)"
apt-get check
case "$(uname -r)" in
    7.4.0-prism-beta1|7.4.0-prism-beta3|7.4.0-prism-beta3-pc|7.4.0-prism-beta4) ;;
    *) exit 1 ;;
esac
mokutil --sb-state | grep -F 'SecureBoot enabled'
for cfg in /boot/grub/{grub,custom}.cfg; do
    grub-script-check "$cfg"
done
fallback=$(cat /var/lib/prismos/boot-keys/fallback)
for kernel in "$(uname -r)" "$fallback"; do
    test -s "/boot/initrd.img-$kernel"
    grep -Fq "/vmlinuz-$kernel " /boot/grub/{grub,custom}.cfg
    sbverify --list "/boot/vmlinuz-$kernel" | grep -F 'signature 1'
    test -n "$(modinfo -k "$kernel" -F signer nvidia)"
    test "$(modinfo -k "$kernel" -F version nvidia)" = 620.85.02
done
for unit in ssh NetworkManager sddm bluetooth systemd-resolved; do
    systemctl is-active --quiet "$unit" || { echo "$unit inactive" >&2; exit 1; }
done
test -x /usr/lib/udev/mtp-probe
systemctl is-system-running
bash ./check-firmware.sh
nvidia-smi --query-gpu=name,driver_version --format=csv
python3 -c 'import apt,sys; assert sys.version_info[:2] == (3,13)'
python3.15 - <<'PY'
import _decimal, ctypes, sqlite3, ssl, sys, tkinter, venv
assert sys.version_info[:3] == (3, 15, 3)
with sqlite3.connect(":memory:") as db:
    assert db.execute("select sqlite_version()").fetchone()[0] == "3.55.0"
    print("Python", sys.version.split()[0], "SQLite", sqlite3.sqlite_version)
PY
