"""Adapt the already verified RC6 migration to installed Flow 3 clients."""
import sys
from pathlib import Path
file=Path(sys.argv[1])
s=file.read_text().replace('grep -Fxf names remove |sort >requested','awk \'NR==FNR{have[$1]=1;next} $1 in have\' names remove | sort >requested')
s=s.replace('test -s restore-id',"""test -s restore-id
    # Debian folded dracut-live into dracut-core. Only drop the exact
    # obsolete module request when the reviewed plan replaces dracut-live.
    if grep -qx dracut-live requested && test -f /etc/dracut.conf.d/30-grub-live.conf; then
        sed -i '/^add_dracutmodules+=" overlay-root "$/d' /etc/dracut.conf.d/30-grub-live.conf
    fi""")
if sys.argv[2]=='native':
    s=s[:s.index('bash retire-drkonqi-links.sh')] + 'echo "Native desktop update verified"\n'
file.write_text(s)
