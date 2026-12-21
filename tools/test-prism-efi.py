"""Test the installer EFI helper with simulated disks and firmware only."""
import importlib.machinery
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

script = Path(__file__).resolve().parents[1] / "packages/prismos-base/files/libexec/prism-efi"
loader = importlib.machinery.SourceFileLoader("prism_efi", str(script))
efi = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
loader.exec_module(efi)
GUID = "12121212-eeee-aaaa-bbbb-0123456789ab"
ENTRY = rf"Boot000A* Prism OS  HD(7,GPT,{GUID},0x800,0x100000)/File(\EFI\prismos\shimx64.efi)"
OTHER = "Boot0003* Windows Boot Manager  HD(1,GPT,other,0,0)"


class TestPrismEFI(unittest.TestCase):
    def test_register_nvme_partition(self):
        before = f"BootOrder: 0003\n{OTHER}"
        after = f"BootOrder: 000A,0003\n{ENTRY}\n{OTHER}"
        with patch.object(efi, "output", side_effect=[
                "/dev/nvme1n1p7", f"nvme1n1 7 {GUID}", before, after]), \
                patch.object(efi.subprocess, "run") as run:
            efi.register()
            run.assert_called_once_with(
                ["efibootmgr", "--create", "--disk", "/dev/nvme1n1", "--part", "7",
                 "--label", "Prism OS", "--loader", r"\EFI\prismos\shimx64.efi"], check=True)

    def test_repair_preserves_boot_order(self):
        for order in ("0003,000A", "0003"):
            with self.subTest(order=order), patch.object(efi, "output", side_effect=[
                    "/dev/sda7", f"sda 7 {GUID}", f"BootOrder: {order}\n{OTHER}\n{ENTRY}"]), \
                    patch.object(efi.subprocess, "run") as run:
                efi.register()
                if order == "0003":
                    run.assert_called_once_with(["efibootmgr", "--bootorder", "000A,0003"], check=True)
                else:
                    run.assert_not_called()

    def test_match_disk_and_signed_loader(self):
        self.assertEqual(efi.entry_id(ENTRY, GUID.upper()), "000A")
        self.assertIsNone(efi.entry_id(ENTRY, "other"))
        self.assertIsNone(efi.entry_id(ENTRY.replace("shimx64", "grubx64"), GUID))
        self.assertIsNone(efi.entry_id(ENTRY.replace("Prism OS", "Debian"), GUID))

    def test_firmware_write_failure_keeps_fallback(self):
        with tempfile.TemporaryDirectory() as tmp:
            esp = Path(tmp)
            vendor, fallback = esp / "EFI/prismos", esp / "EFI/BOOT"
            vendor.mkdir(parents=True)
            fallback.mkdir()
            for name in ("shimx64.efi", "grubx64.efi", "grub.cfg"):
                (vendor / name).write_text(name)
            with patch.object(efi, "ESP", esp), patch.object(efi, "VENDOR", vendor), \
                    patch.object(efi.os.path, "ismount", return_value=True), \
                    patch.object(efi.sys, "argv", ["prism-efi"]), \
                    patch.object(efi.subprocess, "run"), \
                    patch.object(efi, "register", side_effect=PermissionError("read-only")):
                efi.main()
            self.assertEqual((fallback / "grub.cfg").read_text(), "grub.cfg")
            self.assertEqual((vendor / "BOOTX64.CSV").read_text(encoding="utf-16-le").strip(),
                             "shimx64.efi,Prism OS,,Prism OS")


if __name__ == "__main__":
    unittest.main()
