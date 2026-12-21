import subprocess
import tempfile
import unittest
from pathlib import Path


class FirstEac(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        source = Path(__file__).resolve().parents[1] / "data/prism-first-eac"
        self.script = source.read_text()
        for directory in ("/etc/", "/var/", "/usr/", "/run/"):
            self.script = self.script.replace(directory, str(self.root) + directory)
        self.pending = self.file("etc/prismos/prism-eac-pending")
        self.file("etc/prismos/32bit")
        self.file("etc/group", "sudo:x:27:root,player\n")
        self.file("etc/passwd", "root:x:0:0::/:/bin/sh\nother:x:1000:1000::/:/bin/sh\nplayer:x:1017:1017::/:/bin/sh\n")
        self.log = self.root / "called"
        self.file("usr/libexec/prismos/settings-game-ready",
                  '#!/bin/sh\necho "$PKEXEC_UID $1" >> called\ntest ! -e offline\n').chmod(0o755)

    def file(self, name, data=""):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(data)
        return path

    def check(self, expected):
        result = subprocess.run(["sh", "-ec", self.script], cwd=self.root)
        self.assertEqual(result.returncode, expected)
        self.assertEqual(self.pending.exists(), expected == 75)

    def test_retry_and_stop_after_success(self):
        self.file("var/lib/prismos/first-boot-setup")
        self.check(75)
        self.assertFalse(self.log.exists())
        (self.root / "var/lib/prismos/first-boot-setup").unlink()
        offline = self.file("offline")
        self.check(75)
        offline.unlink()
        self.check(75)  # Missing service even though setup returned success.
        self.file("usr/local/bin/easyanticheat_eos").chmod(0o755)
        self.file("usr/lib/systemd/system/easyanticheat_eos.socket")
        self.file("var/lib/easyanticheat_eos/authorizedusers/1017")
        self.check(0)
        self.check(0)
        self.assertEqual(self.log.read_text().splitlines(), ["1017 anticheat"] * 3)

    def test_only_offline_download_failure_unblocks_bundled_steam(self):
        deferred = self.root / "run/prism-eac-deferred"
        deferred.parent.mkdir()
        helper = self.root / "usr/libexec/prismos/settings-game-ready"
        helper.write_text("#!/bin/sh\necho failed service 6\nexit 1\n")
        self.check(75)
        self.assertFalse(deferred.exists())
        self.file("usr/share/prism-offline/apt.conf")
        helper.write_text("#!/bin/sh\necho failed service 5\nexit 1\n")
        self.check(75)
        self.assertFalse(deferred.exists())
        helper.write_text("#!/bin/sh\necho failed service 6\nexit 1\n")
        self.check(75)
        self.assertTrue(deferred.exists())

    def test_steam_waits_for_eac(self):
        steam = (Path(__file__).resolve().parents[1] / "data/prism-first-steam").read_text()
        for directory in ("/etc/", "/usr/", "/run/"):
            steam = steam.replace(directory, str(self.root) + directory)
        waiting = self.file("etc/prismos/prism-steam-pending")
        self.file("usr/libexec/prismos/settings-steam",
                  "#!/bin/sh\necho steam >> called\n").chmod(0o755)
        # Stop at the first wait instead of sleeping indefinitely in the test.
        steam = steam.replace("sleep 2", "exit 75")
        def run():
            return subprocess.run(["sh", "-ec", steam], cwd=self.root).returncode
        self.assertEqual(run(), 75)
        self.assertTrue(waiting.exists())
        self.assertFalse(self.log.exists())
        self.file("run/prism-eac-deferred")
        self.assertEqual(run(), 75)
        self.file("usr/share/prism-offline/apt.conf")
        self.assertEqual(run(), 0)
        self.assertFalse(waiting.exists())
        self.assertEqual(run(), 0)
        self.assertEqual(self.log.read_text(), "steam\n")

    def test_restricted_profiles(self):
        for level in ("strict", "maximum"):
            self.pending.touch()
            self.file("etc/prismos/protection-level", level)
            self.check(0)
        self.assertFalse(self.log.exists())

    def test_disabled_32bit(self):
        (self.root / "etc/prismos/32bit").unlink()
        self.check(0)
        self.assertFalse(self.log.exists())
