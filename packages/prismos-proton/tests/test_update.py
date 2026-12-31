import hashlib
import os
import runpy
import shutil
import tarfile
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch


class ProtonUpdate(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        home = Path(tmp.name)
        self.root = home / ".local/share/Steam"
        (self.root / "steamapps").mkdir(parents=True)
        self.update = runpy.run_path(str(Path(__file__).resolve().parents[1] / "data/prismos-proton"))["update"]
        self.g = self.update.__globals__
        env = patch.dict(os.environ, XDG_DATA_HOME=str(home / ".local/share"))
        env.start()
        self.addCleanup(env.stop)
        self.g.update(HOME=str(home), SHARE=str(home), CACHE=str(home / "cache"),
                      CONFIG=str(home / ".config/prismos"), STATE=str(home / "state"),
                      notify_setup=lambda message: None, steam_running=lambda: False,
                      latest_release=lambda: self.release)
        self.shortcut = self.g["steam_shortcut"]
        self.entry = home / "steam.desktop"
        self.entry.write_text("[Desktop Entry]\nName=Steam\nExec=/usr/bin/steam %U\nIcon=steam\n")
        self.desktop = home / "My Desktop"
        self.g["steam_shortcut"] = lambda: self.shortcut(self.entry)
        lookup = patch("subprocess.check_output", return_value=str(self.desktop) + "\n")
        self.lookup = lookup.start()
        self.addCleanup(lookup.stop)
        self.version = Path(self.g["tool_dir"](self.root)) / "version"
        self.version.parent.mkdir(parents=True)
        self.version.write_text("GE-Proton11-19")
        (home / "prismos-run").touch()
        archive = home / "fixture.tar.gz"
        with tarfile.open(archive, "w:gz") as tar:
            tar.add(home / "prismos-run", arcname="GE-Proton11-20/proton")
        self.release = dict(version="GE-Proton11-20", file=archive.name, url=archive.as_uri(),
                            sha512=hashlib.sha512(archive.read_bytes()).hexdigest())
        (home / "prismos-run").chmod(0o755)
        runtime = home / "runtime.tar.xz"
        with tarfile.open(runtime, "w:xz") as tar:
            for name in ("run", "pressure-vessel/bin/pressure-vessel-wrap"):
                tar.add(home / "prismos-run", arcname="SteamLinuxRuntime_4/" + name)
        self.release["runtime"] = dict(appid="4183110", file=runtime.name, url=runtime.as_uri(),
                                       sha256=hashlib.sha256(runtime.read_bytes()).hexdigest())
        self.g.update(pinned=lambda: self.release, OFFLINE=str(home / "offline"))
        self.runtime = self.root / "steamapps/common/SteamLinuxRuntime_4"

    def fresh(self):
        shutil.rmtree(self.root)
        home = Path(self.g["HOME"])
        marker = home / ".config/prism-proton-pending"
        marker.parent.mkdir()
        marker.touch()
        (home / "32bit").touch()
        self.g["pinned"] = lambda: self.release
        return marker, lambda: self.g["first_login"](home, "/bin/true")

    def test_first_login_waits_for_steam_then_installs_once(self):
        marker, login = self.fresh()
        waiting = Path(self.g["HOME"]) / "prism-steam-pending"
        waiting.touch()
        self.assertEqual(login(), 75)
        self.assertFalse(self.root.exists())
        shortcut = self.desktop / "steam.desktop"
        self.assertFalse(shortcut.exists())
        waiting.unlink()
        self.assertEqual(login(), 0)
        self.assertTrue(self.g["runtime_ready"](self.runtime))
        self.assertEqual(shortcut.read_bytes(), self.entry.read_bytes())
        self.assertTrue(shortcut.is_symlink())
        self.assertTrue(shortcut.samefile(self.entry))
        self.entry.write_text("[Desktop Entry]\nName=Steam\nExec=/usr/bin/steam %U\nIcon=updated\n")
        self.assertIn("Icon=updated", shortcut.read_text())
        shortcut.unlink()
        self.assertFalse(marker.exists())
        cfg = self.g["vdf_read"](self.root / "config/config.vdf")
        mapping = cfg["InstallConfigStore"]["Software"]["Valve"]["Steam"]["CompatToolMapping"]
        self.assertEqual(mapping["0"]["name"], "prismos-proton")
        shutil.rmtree(self.version.parent)
        self.assertEqual(login(), 0)
        self.assertFalse(self.version.exists())
        self.assertFalse(shortcut.exists())

    def test_runtime_retry_after_ge_and_preserve_steam_copy(self):
        marker, login = self.fresh()
        pin = self.release["runtime"]
        digest = pin["sha256"]
        pin["sha256"] = "0" * 64
        self.assertEqual(login(), 75)
        self.assertTrue(marker.exists() and self.version.exists())
        self.assertFalse(self.runtime.exists())
        pin["sha256"] = digest
        self.release["url"] = "file:///missing-ge"
        self.assertEqual(login(), 0)
        self.assertFalse(marker.exists())
        (self.runtime / "run").write_text("Steam copy")
        with patch("urllib.request.urlopen", side_effect=AssertionError):
            self.assertEqual(self.g["install"](), 0)
        self.assertEqual((self.runtime / "run").read_text(), "Steam copy")

    def test_offline_runtime_without_network(self):
        marker, login = self.fresh()
        offline = Path(self.g["OFFLINE"])
        offline.mkdir()
        for pin in (self.release, self.release["runtime"]):
            shutil.copy(Path(self.g["HOME"]) / pin["file"], offline)
        with patch("urllib.request.urlopen", side_effect=AssertionError):
            self.assertEqual(login(), 0)
        self.assertFalse(marker.exists())
        self.assertTrue(self.g["runtime_ready"](self.runtime))

    def test_missing_launcher_and_existing_link(self):
        self.shortcut(self.entry.with_suffix(".missing"))
        shortcut = self.desktop / "steam.desktop"
        self.assertFalse(os.path.lexists(shortcut))
        self.desktop.mkdir(exist_ok=True)
        shortcut.symlink_to("custom.desktop")
        self.shortcut(self.entry)
        self.assertEqual(os.readlink(shortcut), "custom.desktop")

    def test_disabled_and_custom_desktops(self):
        self.lookup.return_value = self.g["HOME"] + "\n"
        self.entry.rename(self.entry.with_suffix(".source"))
        self.shortcut(self.entry.with_suffix(".source"))
        self.assertFalse(self.entry.exists())
        self.lookup.return_value = str(self.desktop)
        self.desktop.mkdir()
        shortcut = self.desktop / "steam.desktop"
        shortcut.write_text("custom")
        self.shortcut(self.entry.with_suffix(".source"))
        self.assertEqual(shortcut.read_text(), "custom")

    def test_first_login_retry_and_running_client(self):
        marker, login = self.fresh()
        url = self.release["url"]
        self.release["url"] = "file:///missing-prism-test-fixture"
        self.assertEqual(login(), 75)
        self.assertTrue(marker.exists())
        self.release["url"] = url
        self.g["steam_running"] = lambda: True
        self.assertEqual(login(), 75)
        self.assertFalse((self.root / "config/config.vdf").exists())
        self.g["steam_running"] = lambda: False
        self.assertEqual(login(), 0)
        self.assertFalse(marker.exists())

    def test_first_login_respects_protection(self):
        marker, login = self.fresh()
        (Path(self.g["HOME"]) / "protection-level").write_text("strict")
        self.assertEqual(login(), 0)
        self.assertFalse(marker.exists())
        self.assertFalse(self.root.exists())

    def test_upgrade_then_no_downgrade(self):
        self.assertEqual(self.update(), 0)
        self.assertTrue((self.version.parent / "ge/proton").is_file())
        self.assertEqual(self.update(), 0)
        self.release["version"] = "GE-Proton11-9"
        self.assertEqual(self.update(), 0)
        self.assertEqual(self.version.read_text().strip(), "GE-Proton11-20")

    def test_running_steam(self):
        self.g["steam_running"] = lambda: True
        self.assertEqual(self.update(), 7)
        self.assertEqual(self.version.read_text(), "GE-Proton11-19")

    def test_bad_checksum(self):
        self.release["sha512"] = "0" * 128
        self.assertEqual(self.update(), 5)
        self.assertEqual(self.version.read_text(), "GE-Proton11-19")


if __name__ == "__main__":
    unittest.main()
