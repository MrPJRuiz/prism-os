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

    @patch.object(steam, "launch")
    def test_merge_replace_restore(self, launch):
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
        launch.assert_not_called()

    def test_missing_app(self):
        self.path.write_text('"UserLocalConfigStore" {}')
        steam.main("apply", self.key, self.flags)
        self.assertEqual(steam.location(self.path.read_text(), "123")[2].value, self.flags)
        steam.main("restore", self.key)
        self.assertIsNone(steam.location(self.path.read_text(), "123")[2])

    @patch.object(steam, "launch")
    def test_no_restart_for_missing_backup_or_game(self, launch):
        self.running.return_value = True
        self.assertIn("No saved", steam.main("restore", self.key)["message"])
        (self.library / "appmanifest_123.acf").unlink()
        steam.main("apply", self.key, self.flags)
        launch.assert_not_called()
        self.assertEqual(self.path.read_bytes(), self.text.encode())

    @patch.object(steam, "launcher", return_value=["steam"])
    @patch.object(steam.time, "sleep")
    @patch.object(steam, "launch")
    def test_restore_refuses_game_or_unknown_status(self, launch, sleep, launcher):
        steam.main("apply", self.key, self.flags)
        before = self.path.read_bytes()
        self.running.return_value = True
        for reason in (steam.GAME_BUSY, steam.UNKNOWN):
            with patch.object(steam, "idle_client", side_effect=ValueError(reason)):
                result = steam.main("restore", self.key)
            self.assertEqual(result["message"], reason)
            self.assertTrue(result["accounts"][0]["games"][0]["applied"])
            self.assertEqual(self.path.read_bytes(), before)
        launch.assert_not_called()

    @patch.object(steam, "launcher", return_value=["steam"])
    @patch.object(steam, "idle_client", return_value="42")
    @patch.object(steam.time, "sleep")
    def test_restore_restarts_after_restoring_original(self, sleep, client, launcher):
        steam.main("apply", self.key, self.flags)
        self.running.return_value = True
        commands = []

        def start(args):
            commands.append(args)
            if "-shutdown" in args:
                self.assertIn("FRAME_RATE", self.path.read_text())
                self.running.return_value = False
            else:
                self.assertEqual(self.path.read_bytes(), self.text.encode())
                self.running.return_value = True
            return unittest.mock.Mock(poll=lambda: 0)

        with patch.object(steam, "launch", side_effect=start):
            result = steam.main("restore", self.key)
        self.assertEqual(commands, [["steam", "-shutdown"], ["steam"]])
        self.assertIn("restored", result["message"])
        self.assertFalse(result["accounts"][0]["games"][0]["applied"])

    def test_game_signals(self):
        for name, argv, group, environment in [
            ("game", b"", b"", b"SteamAppId=123"),
            ("wine", b"", b"", b"STEAM_COMPAT_DATA_PATH=/prefix"),
            ("stream", b"", b"", b"SteamGameId=98765"),
            ("reaper", b"reaper\0SteamLaunch AppId=123", b"", b""),
            ("game", b"", b"0::/app.slice/steam-app-123.scope", b""),
            ("game", b"/games/steamapps/common/Test/bin/game", b"", b""),
            ("gamescope", b"", b"", b""),
        ]:
            self.assertTrue(steam.game_process(name, argv, group, environment), name)
        self.assertFalse(steam.game_process("steam", b"steam", b"", b"SteamAppId=0"))

    def test_idle_identity_and_game_scan(self):
        proc = self.home / "proc"
        client = proc / "234"
        client.mkdir(parents=True)
        (client / "comm").write_text("steam")
        (client / "status").write_text("PPid:\t1\n")
        (client / "cmdline").write_bytes(b"steam")
        (client / "environ").write_bytes(b"SteamAppId=0")
        (client / "cgroup").write_bytes(b"")
        (self.root / "steam").touch()
        (client / "exe").symlink_to(self.root / "steam")
        self.assertEqual(steam.idle_client(self.root, proc), "234")
        with self.assertRaises(ValueError):
            steam.idle_client(self.library, proc)
        (client / "environ").write_bytes(b"SteamGameId=123")
        with self.assertRaisesRegex(ValueError, "game is running"):
            steam.idle_client(self.root, proc)

    @patch.object(steam, "launcher", return_value=["steam"])
    @patch.object(steam.time, "sleep")
    @patch.object(steam, "launch")
    def test_game_starts_before_shutdown(self, launch, sleep, launcher):
        self.running.return_value = True
        with patch.object(steam, "idle_client", side_effect=["42", ValueError(steam.GAME_BUSY)]):
            result = steam.main("apply", self.key, self.flags)
        launch.assert_not_called()
        self.assertFalse(result.get("waiting"))
        self.assertIn("game is running", result["message"])
        self.assertEqual(self.path.read_bytes(), self.text.encode())

    @patch.object(steam, "launcher", return_value=["steam"])
    @patch.object(steam, "idle_client", return_value="42")
    @patch.object(steam.time, "sleep")
    def test_shutdown_reloads_and_relaunches(self, sleep, client, launcher):
        self.running.return_value = True
        commands = []
        def start(args):
            commands.append(args)
            if "-shutdown" in args:
                self.path.write_bytes(self.text.replace("foo", "synced").encode())
                self.running.return_value = False
            else:
                self.assertIn("synced env " + self.flags, self.path.read_text())
                self.running.return_value = True
            return unittest.mock.Mock(poll=lambda: 0)
        with patch.object(steam, "launch", side_effect=start):
            result = steam.main("apply", self.key, self.flags)
        self.assertTrue(result["running"])
        self.assertEqual(commands, [["steam", "-shutdown"], ["steam"]])

    @patch.object(steam, "launcher", return_value=["steam"])
    @patch.object(steam, "idle_client", return_value="42")
    @patch.object(steam.time, "sleep")
    @patch.object(steam.time, "monotonic", side_effect=[0, 40])
    @patch.object(steam, "launch")
    def test_no_force_or_write_on_timeout(self, launch, clock, sleep, client, launcher):
        self.running.return_value = True
        result = steam.main("apply", self.key, self.flags)
        self.assertIn("did not finish", result["message"])
        launch.assert_called_once_with(["steam", "-shutdown"])
        self.assertEqual(self.path.read_bytes(), self.text.encode())

    @patch.object(steam, "launcher", return_value=["steam"])
    @patch.object(steam, "idle_client", return_value="42")
    @patch.object(steam.time, "sleep")
    def test_reopen_after_invalid_shutdown_write(self, sleep, client, launcher):
        self.running.return_value = True
        def start(args):
            if "-shutdown" in args:
                self.path.write_text("incomplete")
                self.running.return_value = False
            else:
                self.running.return_value = True
            return unittest.mock.Mock(poll=lambda: 0)
        with patch.object(steam, "launch", side_effect=start):
            result = steam.main("apply", self.key, self.flags)
        self.assertTrue(result["running"])
        self.assertIn("not applied", result["message"])
        self.assertEqual(self.path.read_text(), "incomplete")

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
