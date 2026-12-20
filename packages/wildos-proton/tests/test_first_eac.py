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
        for directory in ("/etc/", "/var/", "/usr/"):
            self.script = self.script.replace(directory, str(self.root) + directory)
        self.pending = self.file("etc/wildos/prism-eac-pending")
        self.file("etc/wildos/32bit")
        self.file("etc/group", "sudo:x:27:root,player\n")
        self.file("etc/passwd", "root:x:0:0::/:/bin/sh\nother:x:1000:1000::/:/bin/sh\nplayer:x:1017:1017::/:/bin/sh\n")
        self.log = self.root / "called"
        self.file("usr/libexec/wildos/settings-game-ready",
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
        self.file("var/lib/wildos/first-boot-setup")
        self.check(75)
        self.assertFalse(self.log.exists())
        (self.root / "var/lib/wildos/first-boot-setup").unlink()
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

    def test_restricted_profiles(self):
        for level in ("strict", "maximum"):
            self.pending.touch()
            self.file("etc/wildos/protection-level", level)
            self.check(0)
        self.assertFalse(self.log.exists())

    def test_disabled_32bit(self):
        (self.root / "etc/wildos/32bit").unlink()
        self.check(0)
        self.assertFalse(self.log.exists())
