import hashlib
import runpy
import tarfile
import tempfile
import unittest
from pathlib import Path


class ProtonUpdate(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        home = Path(tmp.name)
        self.root = home / ".local/share/Steam"
        (self.root / "steamapps").mkdir(parents=True)
        self.update = runpy.run_path(str(Path(__file__).resolve().parents[1] / "data/wildos-proton"))["update"]
        self.g = self.update.__globals__
        self.g.update(HOME=str(home), SHARE=str(home), CACHE=str(home / "cache"),
                      steam_running=lambda: False, latest_release=lambda: self.release)
        self.version = Path(self.g["tool_dir"](self.root)) / "version"
        self.version.parent.mkdir(parents=True)
        self.version.write_text("GE-Proton11-19")
        (home / "wildos-run").touch()
        archive = home / "fixture.tar.gz"
        with tarfile.open(archive, "w:gz") as tar:
            tar.add(home / "wildos-run", arcname="GE-Proton11-20/proton")
        self.release = dict(version="GE-Proton11-20", file=archive.name, url=archive.as_uri(),
                            sha512=hashlib.sha512(archive.read_bytes()).hexdigest())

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
