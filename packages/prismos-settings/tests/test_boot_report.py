import json
from pathlib import Path
import runpy
import unittest
from unittest.mock import patch


check = runpy.run_path(str(Path(__file__).parents[1] / "data/anticheat-check"))


class BootReportTest(unittest.TestCase):
    def test_missing_volatile_variables(self):
        evidence = dict(boot="current", SecureBoot=1, SetupMode=0,
                        kernel="enabled", lockdown="on")
        result = self.probe(evidence, taint="O")
        self.assertEqual(result["secure_boot"], "on")
        self.assertEqual(result["lockdown"], "on")
        for change in (dict(kernel="disabled"), dict(lockdown="off"), dict(kernel=None)):
            self.assertEqual(self.probe(evidence | change)["secure_boot"], "firmware_only")
        self.assertEqual(self.probe(evidence | dict(MokSBStateRT=1))["secure_boot"],
                         "validation_disabled")
        self.assertEqual(self.probe(evidence | dict(kernel="disabled"), b"\x06\0\0\0\1")["secure_boot"],
                         "firmware_only")

    def probe(self, report, runtime=b"", taint="OE"):
        def read(path, mode="r"):
            if path == check["BOOT_REPORT"]:
                return json.dumps(report)
            if path.endswith("/boot_id"):
                return "current"
            if "/efivars/SecureBoot-" in path:
                return runtime
            if path == "/proc/modules":
                return "nvidia 1 1 - Live 0"
            if path == "/sys/module/nvidia/taint":
                return taint
            return b"" if mode == "rb" else ""

        with patch.dict(check["main"].__globals__, read=read, run=lambda *a: "",
                        built_here=lambda: {"nvidia": "test"},
                        modinfo=lambda path: ("Prism", "1234")), \
                patch("os.path.isdir", return_value=True), \
                patch("os.path.exists", return_value=False), patch("builtins.print") as output:
            check["main"]()
            return json.loads(output.call_args.args[0])

    def test_firmware_only_and_untrusted_signature(self):
        result = self.probe(dict(boot="current", SecureBoot=1, SetupMode=0,
                                 serial="1234", cert=check["INSTALL_CERT"]))
        self.assertEqual(result["secure_boot"], "firmware_only")
        self.assertTrue(result["built"][0]["covered"])
        self.assertEqual(result["untrusted"], ["nvidia"])

    def test_old_boot_does_not_establish_trust(self):
        result = self.probe(dict(boot="old", SecureBoot=1, serial="1234"))
        self.assertEqual(result["secure_boot"], "unknown")
        self.assertFalse(result["built"][0]["covered"])

    def test_runtime_and_validation(self):
        on = bytes([7, 0, 0, 0, 1])
        for report, state in [({}, "on"), ({"SetupMode": 1}, "setup"),
                              ({"MokSBStateRT": 1}, "validation_disabled")]:
            result = self.probe(dict(report, boot="current"), on, "O")
            self.assertEqual(result["secure_boot"], state)
            self.assertFalse(result["untrusted"])


if __name__ == "__main__":
    unittest.main()
