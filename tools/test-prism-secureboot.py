#!/usr/bin/env python3
"""Exercise the installer probe without accessing host firmware or disks."""
from pathlib import Path
import runpy
import subprocess
import tempfile
import unittest
from unittest.mock import patch


probe = runpy.run_path(str(Path(__file__).resolve().parents[1] /
                          "packages/prismos-installer/files/libexec/check-computer"))["secure_boot"]


enroll = runpy.run_path(str(Path(__file__).resolve().parents[1] /
                           "packages/prismos-base/files/libexec/prism-enroll"))


class EnrollmentTest(unittest.TestCase):
    def test_snapshot_only_when_runtime_missing_and_firmware_active(self):
        client = enroll["client"]
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            tool = root / "mokutil-shim"
            tool.touch()
            with patch.dict(client.__globals__, EFI=root, CLIENT=tool, SNAPSHOT=root):
                self.assertEqual(client(), "mokutil")
                for secure, setup, expected in [(1, 1, "mokutil"), (0, 0, "mokutil"),
                                                (1, 0, str(tool))]:
                    (root / "SecureBoot").write_bytes(bytes([secure]))
                    (root / "SetupMode").write_bytes(bytes([setup]))
                    self.assertEqual(client(), expected)
                (root / "SecureBoot-guid").write_bytes(bytes(5))
                self.assertEqual(client(), "mokutil")

    def test_preserve_existing_requests(self):
        queue = enroll["queue"]
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            with patch.dict(queue.__globals__, EFI=root), patch("subprocess.run") as run:
                for var in ["BootNext", "MokNew", "MokAuth", "MokDel", "MokDelAuth", "MokXNew", "MokXDel"]:
                    path = root / (var + "-guid")
                    path.touch()
                    with self.assertRaisesRegex(RuntimeError, "existing"):
                        queue([root / "kernel.der"], "12345678", root)
                    path.unlink()
                run.assert_not_called()


class SecureBootTest(unittest.TestCase):
    def test_shim_validation_disabled(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            mok = root / "mok-variables"
            mok.mkdir()
            (mok / "SecureBoot").write_bytes(bytes([1]))
            (mok / "MokSBStateRT").write_bytes(bytes([1]))
            with patch.dict(probe.__globals__, kernel_boot_state=lambda: "off"):
                self.assertEqual(probe(root), "validation-disabled")

    def test_status(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            var = root / "efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c"
            var.parent.mkdir()
            with patch.dict(probe.__globals__, run=lambda *args: None):
                self.assertEqual(probe(root / "absent"), "legacy")
                self.assertEqual(probe(root), "unknown")
                for data, expected in [(b"", "unknown"), (bytes(4), "unknown"),
                                       (bytes(5), "off"), (bytes(4) + b"\x01", "on"),
                                       (bytes(4) + b"\x02", "unknown"), (bytes(6), "unknown")]:
                    var.write_bytes(data)
                    self.assertEqual(probe(root), expected)

    def test_shim_snapshot(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            var = root / "mok-variables/SecureBoot"
            var.parent.mkdir()
            for value, kernel, expected in [(1, "off", "firmware-on"), (0, "on", "firmware-off"),
                                            (1, "on", "on"), (0, "unknown", "off"),
                                            (2, "unknown", "unknown")]:
                var.write_bytes(bytes([value]))
                with patch.dict(probe.__globals__, kernel_boot_state=lambda: kernel):
                    self.assertEqual(probe(root), expected)

    def test_read_denied(self):
        for line, expected in [("secureboot: Secure boot enabled", "on"),
                               ("secureboot: Secure boot disabled", "off"),
                               ("unrelated Secure boot enabled", "unknown")]:
            result = subprocess.CompletedProcess([], 0, stdout=line)
            with patch("builtins.open", side_effect=PermissionError), \
                    patch.dict(probe.__globals__, run=lambda *args: result):
                self.assertEqual(probe(Path.cwd()), expected)


if __name__ == "__main__":
    unittest.main()
