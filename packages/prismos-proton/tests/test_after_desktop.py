import subprocess
import tempfile
import unittest
from pathlib import Path


class DesktopGate(unittest.TestCase):
    def test_active_user_and_two_responsive_samples(self):
        source = Path(__file__).resolve().parents[1] / "data/prism-after-desktop"
        script = source.read_text().replace("/run/user/", "./")
        mock = """
tick=0
id() { echo 1000; }
loginctl() {
    case "$1:${4-}" in
        list-sessions:*) echo '1 1000 prismos-setup seat0'; echo '2 1000 pj seat0' ;;
        show-session:Type) echo wayland ;;
        show-session:Active) if [ "$tick" = 0 ]; then echo no; else echo yes; fi ;;
    esac
}
busctl() {
    echo "$tick $4" >> probes
    [ "$tick:$4" != 2:org.kde.plasmashell ]
}
sleep() {
    tick=$((tick+1))
    export tick
    test "$tick" -le 4 || exit 90
}
"""
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "1000").mkdir()
            (root / "1000/prismos-desktop-ready").touch()
            result = subprocess.run(
                ["sh", "-c", mock + script, "gate", "sh", "-c", "echo $tick"],
                cwd=root, capture_output=True, text=True, timeout=5, check=True,
            )
            self.assertEqual(result.stdout.strip(), "4")
            self.assertEqual((root / "probes").read_text().splitlines(),
                             [f"{i} org.kde.{app}" for i in range(1, 5)
                              for app in ("KWin", "plasmashell")])
