"""Run with python3 -B tools/test-prism-ssh.py on Linux. No root access required."""
import runpy
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

data = Path(__file__).resolve().parents[1] / "packages/prismos-settings/data"
sys.path.insert(0, str(data))
import prism_ssh as ssh

firewall = runpy.run_path(str(data / "settings-firewall"))


class ServerPackages(unittest.TestCase):
    @patch.object(ssh, "POOL")
    @patch.object(ssh.subprocess, "run")
    def test_refresh_and_select(self, run, pool):
        pool.glob.return_value = [Path("/usr/share/prism-ssh/server.deb")]
        for offline in (False, True):
            run.reset_mock()
            run.side_effect = [SimpleNamespace(returncode=int(offline)),
                               SimpleNamespace(returncode=int(offline)), None]
            ssh.install_server()
            refresh, download, install = [call.args[0] for call in run.call_args_list]
            self.assertIn("update", refresh)
            self.assertIn("--download-only", download)
            self.assertIn("--with-source", install)
            self.assertIn("openssh-server", install)
            self.assertIn("--no-remove", install)
            self.assertNotIn("--allow-downgrades", install)
            self.assertEqual("Dir::Etc::sourcelist=-" in install, offline)

    @patch.object(ssh, "install_server")
    @patch.object(ssh, "ctl", return_value=True)
    @patch.object(Path, "exists", side_effect=[False, True])
    def test_running_server_still_checks_for_updates(self, exists, ctl, update):
        ssh.install()
        update.assert_called_once()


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
