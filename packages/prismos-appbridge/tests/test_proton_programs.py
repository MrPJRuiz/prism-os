"""Exercise the installed-program CLI in a temporary home with a stand-in runtime."""
import fcntl
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import unittest


HELPER = Path(__file__).resolve().parents[1] / "data/open-with-proton"


class ProtonPrograms(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name).resolve()
        self.env = dict(HOME=str(self.home), XDG_DATA_HOME=str(self.home / ".local/share"),
                        PATH=f"{self.home}:/usr/bin:/bin", LANG="C.UTF-8")
        self.desktop = self.home / "My desktop"
        self.desktop.mkdir()
        self.apps = self.home / ".local/share/applications"
        self.setup = self.home / "Downloads/Battle.net-Setup.exe"
        self.setup.parent.mkdir()
        self.setup.touch()
        steam = self.home / ".local/share/Steam"
        tool = steam / "compatibilitytools.d/prismos-proton"
        for name in ("prismos-run", "ge/proton", "ge/files/lib/wine/x86_64-windows/uninstaller.exe"):
            path = tool / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.touch()
        (tool / "ge/toolmanifest.vdf").write_text("4183110")
        xdg = self.home / "xdg-user-dir"
        xdg.write_text('#!/bin/sh\necho "$HOME/My desktop"\n')
        xdg.chmod(0o700)
        runtime = steam / "steamapps/common/SteamLinuxRuntime_4/run"
        runtime.parent.mkdir(parents=True)
        runtime.write_text('''#!/bin/sh
set -eu
echo "$STEAM_COMPAT_DATA_PATH" > "$HOME/prefix"
echo "$4" > "$HOME/target"
dir="$STEAM_COMPAT_DATA_PATH/pfx/drive_c/Program Files (x86)/Battle.net"
case "$4" in
  *Setup.exe)
    mkdir -p "$dir"
    touch "$dir/Battle.net Launcher.exe" "$dir/Battle.net.exe" ;;
  */uninstaller.exe)
    if test -f "$HOME/confirm"; then rm "$dir/Battle.net Launcher.exe" "$dir/Battle.net.exe"; fi ;;
esac
''')
        runtime.chmod(0o700)
        self.cli(self.setup)
        self.data = Path((self.home / "prefix").read_text().strip())
        self.entry, = self.apps.glob("*.desktop")
        self.shortcut = self.desktop / "Battle.net.desktop"

    def cli(self, *args, expected=0):
        result = subprocess.run([sys.executable, "-I", HELPER, *args], env=self.env,
                                capture_output=True, text=True, timeout=10)
        self.assertEqual(result.returncode, expected, result.stderr)
        return result.stderr

    def test_reopen_and_uninstall(self):
        self.cli("--sync", self.data.name)
        self.assertEqual(list(self.desktop.iterdir()), [self.shortcut])
        self.assertTrue(os.access(self.shortcut, os.X_OK))
        self.assertEqual(self.shortcut.read_text(), self.entry.read_text())
        command, = [s for s in self.entry.read_text().splitlines() if s.startswith("Exec=")]
        self.cli(*command.split()[1:])
        self.assertEqual(Path((self.home / "prefix").read_text().strip()), self.data)
        self.assertTrue((self.home / "target").read_text().strip().endswith("/Battle.net Launcher.exe"))
        self.cli("--uninstall", self.entry.stem, expected=1)
        self.assertTrue(self.entry.exists() and self.shortcut.exists())
        self.assertTrue((self.home / "target").read_text().strip().endswith("/uninstaller.exe"))
        (self.home / "confirm").touch()
        self.cli("--uninstall", self.entry.stem)
        self.assertFalse(self.entry.exists() or self.shortcut.exists())
        self.assertTrue(self.data.exists() and self.setup.exists())

    def test_isolated_and_busy(self):
        other = self.setup.with_name("OtherSetup.exe")
        other.touch()
        self.cli(other)
        second = Path((self.home / "prefix").read_text().strip())
        self.assertNotEqual(second, self.data)
        fd = os.open(self.data, os.O_DIRECTORY)
        try:
            fcntl.flock(fd, fcntl.LOCK_SH)
            self.assertIn("Close", self.cli("--remove-prefix", self.entry.stem, expected=1))
        finally:
            os.close(fd)
        self.cli("--remove-prefix", self.entry.stem)
        self.assertTrue(second.is_dir())
        self.assertFalse(self.data.exists() or self.entry.exists() or self.shortcut.exists())
        self.assertTrue((self.home / ".local/share/Trash/files" / self.data.name).exists())

    def test_shared_and_foreign_shortcuts(self):
        (self.data / ".prism-installer").unlink()
        self.assertIn("shared", self.cli("--remove-prefix", self.entry.stem, expected=1))
        self.shortcut.write_text("Someone else's shortcut")
        self.cli("--sync", self.data.name)
        self.assertEqual(self.shortcut.read_text(), "Someone else's shortcut")
        self.assertTrue((self.desktop / "Battle.net (Proton).desktop").exists())

    def test_start_only_windows_link(self):
        drive = self.data / "pfx/drive_c"
        exe = drive / "Program Files/Some Publisher/client.exe"
        exe.parent.mkdir(parents=True)
        exe.touch()
        link = drive / "ProgramData/Microsoft/Windows/Start Menu/Programs/Example.lnk"
        link.parent.mkdir(parents=True)
        header = bytearray(76)
        header[:20] = bytes.fromhex("4c0000000114020000000000c000000000000046")
        header[20] = 2
        path = b"C:\\Program Files\\Some Publisher\\client.exe\0"
        link.write_bytes(header + struct.pack("<7I", 28 + len(path), 28, 1, 0, 28, 0, 0) + path)
        self.cli("--sync", self.data.name)
        self.assertTrue((self.desktop / "Example.desktop").exists())
        self.assertEqual(len(list(self.apps.glob("*.desktop"))), 2)
        self.assertIn("shared", self.cli("--remove-prefix", self.entry.stem, expected=1))

    def test_external_target_and_invalid_identifier(self):
        folder = self.data / "pfx/drive_c/Program Files/Outside"
        folder.mkdir(parents=True)
        (folder / "Outside.exe").symlink_to(self.setup)
        self.cli("--sync", self.data.name)
        self.assertEqual(list(self.apps.glob("*.desktop")), [self.entry])
        self.cli("--remove-prefix", "../" + self.entry.stem, expected=1)
        self.assertTrue(self.data.is_dir() and self.setup.exists())


if __name__ == "__main__":
    unittest.main()
