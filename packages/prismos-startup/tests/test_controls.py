"""Exercise the Settings helper with an isolated GRUB block and no real reboot."""
import contextlib
import io
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch


@unittest.skipUnless(shutil.which("grub-editenv"), "requires grub-editenv")
class Controls(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        src = Path(__file__).parents[1] / "files/startup-ctl"
        self.ns = {"__name__": "startup_ctl"}
        exec(compile(src.read_text().replace("/boot/", tmp.name + "/"), str(src), "exec"), self.ns)
        (self.root / "grub").mkdir()
        subprocess.run(["grub-editenv", self.ns["ENV"], "create"], check=True)
        self.ns["systems"] = lambda: []

    def call(self, *args):
        with patch.object(sys, "argv", ["startup-ctl", *args]), contextlib.redirect_stdout(io.StringIO()) as out:
            self.ns["main"]()
            if args[0] == "status":
                return json.loads(out.getvalue())

    def test_unconfigured_grub_and_preserving_explicit_choices(self):
        self.ns["systems"] = lambda: [dict(kind="prismos"), dict(kind="windows")]
        self.call("sync")
        self.assertEqual(self.call("status")["mode"], "always")
        self.assertEqual(self.call("status")["wait"], 3)
        self.assertNotIn("wsm_mode", self.ns["env_list"]())
        self.call("mode", "always")
        self.call("sync")
        self.assertEqual(self.call("status")["mode"], "always")
        self.call("mode", "hold")
        self.call("wait", "10")
        self.call("sync")
        self.assertEqual(self.call("status")["mode"], "hold")
        self.assertEqual(self.call("status")["wait"], 10)

    def test_installer_uses_selector_defaults(self):
        from pathlib import Path
        script = Path(__file__).resolve().parents[2] / "prismos-installer/files/libexec/finalize-target"
        if not script.is_file():
            self.skipTest("Full repository required for the installer integration test")
        commands = [line.split()[2:] for line in script.read_text().splitlines()
                    if line.strip().startswith("in_target /usr/libexec/prismos/startup-ctl ")]
        self.assertTrue(commands)
        for command in commands:
            self.call(*command)
        self.ns["systems"] = lambda: [dict(kind="prismos")]
        self.assertEqual(self.call("status")["wait"], 3)
        self.assertEqual(self.call("status")["mode"], "always")

    def test_controls(self):
        for key, values in [("mode", ["always", "off", "hold"]),
                            ("wait", ["3", "5", "10", "15", "30"]),
                            ("restore", ["off", "on"]), ("password", ["on", "off"])]:
            for value in values:
                self.call(key, value)
                expected = {"on": True, "off": False}.get(value, value) if key != "mode" else value
                if key == "wait":
                    expected = int(value)
                self.assertEqual(self.call("status")[key], expected)
            with self.assertRaises(SystemExit):
                self.call(key, "invalid")

    def test_sync_repairs_stale_copy(self):
        self.ns["env_set"](wsm_mode="always", wsm_lock="1")
        self.call("sync")
        config = self.ns["read_config"]()
        self.assertEqual((config["mode"], config["password"]), ("always", "1"))

    def test_restarts(self):
        with patch.object(subprocess, "run") as run:
            self.call("firmware")
            run.assert_called_once_with(["systemctl", "reboot", "--firmware-setup"], check=True)
            run.reset_mock()
            self.ns["systems"] = lambda: [dict(kind="windows", id="test", boot_num=0)]
            run.return_value.returncode = 0
            self.call("restart", "test")
            self.assertEqual(run.call_args_list[0].args[0], [self.ns["MANAGER"], "--boot-next", "0"])
            self.assertEqual(run.call_args_list[1].args[0], ["systemctl", "reboot"])


if __name__ == "__main__":
    unittest.main()
