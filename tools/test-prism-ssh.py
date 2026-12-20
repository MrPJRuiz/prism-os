"""Run with python3 -B tools/test-prism-ssh.py on Linux. No root access required."""
import runpy
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

data = Path(__file__).resolve().parents[1] / "packages/wildos-settings/data"
sys.path.insert(0, str(data))
import prism_ssh as ssh

firewall = runpy.run_path(str(data / "settings-firewall"))


class Policy(unittest.TestCase):
    def setUp(self):
        self.opts = dict(port=2222, password=True, forward=False, boot=True, sftp=True,
                         idle=15, tries=3, users=[dict(name="alice", keys=[], only=False)])
        lookup = patch.object(ssh.pwd, "getpwnam", side_effect=lambda name:
                              SimpleNamespace(pw_uid=0 if name == "root" else 1000, pw_shell="/bin/bash"))
        lookup.start()
        self.addCleanup(lookup.stop)

    def test_rejections(self):
        for changes in [dict(port=65536), dict(port=True), dict(tries=0), dict(idle=-1),
                        dict(address="192.168.0.0/16"), dict(users=[]), dict(password=False),
                        dict(users=[dict(name="root", keys=[])]),
                        dict(users=[dict(name="alice", keys=[], only=True)], sftp=False)]:
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                ssh.normalize(self.opts | changes)

    def test_file_only(self):
        self.opts["users"][0]["only"] = True
        config = ssh.render(ssh.normalize(self.opts))
        for line in ("PermitRootLogin no", "AllowUsers alice", "Subsystem sftp internal-sftp",
                     "Match User alice", "ForceCommand internal-sftp", "DisableForwarding yes"):
            self.assertIn(line, config.splitlines())

    def test_network_boundaries(self):
        net = dict(device="eth0", uuid="a", v4=["192.168.0.0/24"], v6=[])
        cfg = dict(services=dict(ssh=True, files=False, remote=False), discovery=False,
                   networks={}, rules=[])
        for level, address, allowed in [("home", "192.168.0.8", True), ("home", "10.0.0.1", False),
                                        ("public", "", False), (None, "", False)]:
            cfg["networks"]["a"] = level
            with self.subTest(level=level, address=address), patch.object(
                    ssh, "read", return_value=ssh.normalize(self.opts | dict(address=address))):
                rules = firewall["ruleset"](cfg, "normal", [net], [], ["tcp dport 2222 accept"])
                before, _ = rules.split("tcp dport 2222 drop")
                self.assertEqual("tcp dport 2222 accept" in before, allowed)
                if allowed:
                    self.assertIn("ip saddr 192.168.0.8 tcp dport 2222 accept", before)


if __name__ == "__main__":
    unittest.main()
