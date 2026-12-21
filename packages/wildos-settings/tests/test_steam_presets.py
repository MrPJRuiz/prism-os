"""Exercise the actual file updates on temporary Steam libraries."""
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "data"))
import steam_presets as steam


class SteamPresetsTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name)
        env = patch.dict(os.environ, HOME=temp.name, XDG_DATA_HOME="", XDG_STATE_HOME="")
        env.start()
        self.addCleanup(env.stop)
        self.root = self.home / ".local/share/Steam"
        self.library = self.home / "Other drive/steamapps"
        self.library.mkdir(parents=True)
        (self.root / "steamapps").mkdir(parents=True)
        (self.root / "steamapps/libraryfolders.vdf").write_text(
            '"libraryfolders" { "1" { "path" "' + str(self.library.parent) + '" } }')
        (self.library / "appmanifest_123.acf").write_text('"AppState" {"appid" "123" "name" "Example"}')
        self.path = self.root / "userdata/42/config/localconfig.vdf"
        self.path.parent.mkdir(parents=True)
        self.text = ('"UserLocalConfigStore" { // comment\r\n"Software" { "Valve" { "steam" { "Apps" {'
                     '"789" { "LaunchOptions" "untouched" } "123" { "launchoptions" "foo %command% -x" } } } } } }')
        self.path.write_bytes(self.text.encode())
        monitor = patch.object(steam, "running", return_value=False)
        self.running = monitor.start()
        self.addCleanup(monitor.stop)
        self.key = steam.main()["accounts"][0]["games"][0]["value"]
        self.flags = "DXVK_FRAME_RATE=60 VKD3D_FRAME_RATE=60 %command%"

    def test_merge_replace_restore(self):
        other = self.root / "userdata/50/config/localconfig.vdf"
        other.parent.mkdir(parents=True)
        other.write_bytes(self.text.encode())
        steam.main("apply", self.key, self.flags)
        expected = self.text.replace("foo %command%", "foo env " + self.flags)
        self.assertEqual(self.path.read_bytes(), expected.encode())
        steam.main("apply", self.key, self.flags)
        self.assertEqual(self.path.read_bytes(), expected.encode())
        steam.main("apply", self.key, "PROTON_USE_WINED3D=1 %command%")
        self.assertNotIn("FRAME_RATE", self.path.read_text())
        steam.main("restore", self.key)
        self.assertEqual(self.path.read_bytes(), self.text.encode())
        self.assertEqual(other.read_bytes(), self.text.encode())

    def test_missing_app(self):
        self.path.write_text('"UserLocalConfigStore" {}')
        steam.main("apply", self.key, self.flags)
        self.assertEqual(steam.location(self.path.read_text(), "123")[2].value, self.flags)
        steam.main("restore", self.key)
        self.assertIsNone(steam.location(self.path.read_text(), "123")[2])

    def test_running_or_removed(self):
        self.running.return_value = True
        self.assertTrue(steam.main("apply", self.key, self.flags)["waiting"])
        self.running.return_value = False
        (self.library / "appmanifest_123.acf").unlink()
        steam.main("apply", self.key, self.flags)
        self.assertEqual(self.path.read_bytes(), self.text.encode())

    def test_external_changes(self):
        steam.main("apply", self.key, self.flags)
        custom = self.text.replace("foo", "custom")
        self.path.write_bytes(custom.encode())
        for action in ("restore", "apply"):
            steam.main(action, self.key, self.flags)
            self.assertEqual(self.path.read_bytes(), custom.encode())

    def test_malformed_and_duplicate(self):
        for text in (self.text[:-1], self.text.replace('"123" {', '"123" { "LaunchOptions" "duplicate" ')):
            self.path.write_bytes(text.encode())
            steam.main("apply", self.key, self.flags)
            self.assertEqual(self.path.read_bytes(), text.encode())

    def test_flatpak(self):
        flat = self.home / ".var/app/com.valvesoftware.Steam/data/Steam"
        flat.parent.mkdir(parents=True)
        self.root.rename(flat)
        account = steam.main()["accounts"][0]
        self.assertTrue(account["flatpak"])
        self.assertNotEqual(account["games"][0]["value"], self.key)

    def test_args_and_escaping(self):
        original = r'-name "Player" -dir C:\Test'
        self.assertEqual(steam.merge(self.flags, original), self.flags + " " + original)
        text = steam.edit(self.text, "123", original)
        self.assertEqual(steam.location(text, "123")[2].value, original)
        with self.assertRaises(ValueError):
            steam.merge("bad %command%", original)


if __name__ == "__main__":
    unittest.main()
