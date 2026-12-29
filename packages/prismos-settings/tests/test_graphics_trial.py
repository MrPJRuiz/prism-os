import subprocess
import tempfile
import unittest
from pathlib import Path


class Trial(unittest.TestCase):
    def test_wizard_then_desktop(self):
        script = (Path(__file__).parents[1] / "data/graphics-driver-trial").read_text()
        with tempfile.TemporaryDirectory() as tmp:
            script = script.replace("/var/lib/prismos", tmp).replace("/run/user", tmp)
            state = Path(tmp) / "graphics-driver"
            state.mkdir()
            trial = state / "trial"
            trial.write_text("0")
            (Path(tmp) / "first-boot-setup").touch()
            (Path(tmp) / "984").mkdir()
            (Path(tmp) / "984/prismos-desktop-ready").touch()
            # Stub all privileged actions and simulate a long account setup.
            stub = """
go_back() { exit 80; }
trial_passed() { test "$tick" = 110 || exit 81; exit 0; }
uptime_s() { echo "$tick"; }
session_alive() { test "$1" = 3; }
tick=0
sleep() {
    tick=$((tick + 2))
    if [ "$tick" -lt 108 ]; then test "$(cat "$TRIAL")" = 0 || exit 82; fi
    if [ "$tick" = 110 ]; then mkdir 1000; touch 1000/prismos-desktop-ready; fi
    test "$tick" -lt 120 || exit 83
}
loginctl() {
    case "$1" in
        list-sessions) echo 1; if [ "$tick" -ge 108 ]; then echo 3; fi ;;
        show-session) case "$2:$4" in
            1:Name) echo prismos-setup ;; 3:Name) echo pj ;;
            *:Class) echo user ;; *:Type) echo wayland ;;
            1:User) echo 984 ;; 3:User) echo 1000 ;;
        esac ;;
    esac
}
"""
            script = script.replace('[ -e "$TRIAL" ] || exit 0', stub + '\n[ -e "$TRIAL" ] || exit 0')
            for action in ("early", "watch"):
                subprocess.run(["sh", "-c", script, "trial", action], cwd=tmp, check=True, timeout=5)
            self.assertEqual(trial.read_text().strip(), "1")


if __name__ == "__main__":
    unittest.main()
