"""Test the installer EFI helper with simulated disks and firmware only."""
import importlib.machinery
import importlib.util
from pathlib import Path
import struct
import tempfile
from uuid import UUID
import unittest
from unittest.mock import patch

script = Path(__file__).resolve().parents[1] / "packages/prismos-base/files/libexec/prism-efi"
loader = importlib.machinery.SourceFileLoader("prism_efi", str(script))
efi = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
loader.exec_module(efi)
GUID = "12121212-eeee-aaaa-bbbb-0123456789ab"
ENTRY = rf"Boot000A* Prism OS  HD(7,GPT,{GUID},0x800,0x100000)/File(\EFI\prismos\shimx64.efi)"
OTHER = "Boot0003* Windows Boot Manager  HD(1,GPT,other,0,0)"


def option(label, loader, guid=GUID):
    hd = struct.pack("<BBHIQQ16sBB", 4, 1, 42, 7, 2048, 4096, UUID(guid).bytes_le, 2, 2)
    file = (loader + "\0").encode("utf-16-le")
    path = hd + struct.pack("<BBH", 4, 4, len(file)+4) + file + b"\x7f\xff\x04\x00"
    return (struct.pack("<IIH", 7, 1, len(path)) + (label + "\0").encode("utf-16-le")
            + path + b"optional data")


class TestSingleBoot(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        esp = Path(tmp.name)
        vendor = esp / "EFI/prismos"
        vendor.mkdir(parents=True)
        (vendor / "grub.cfg").touch()
        marker = esp / "single-boot"
        marker.touch()
        self.enterContext(patch.multiple(efi, ESP=esp, VENDOR=vendor, SINGLE=marker))
        self.enterContext(patch.object(efi.os.path, "ismount", return_value=True))
        self.enterContext(patch.object(efi, "partition", return_value=("/dev/vda", "7", GUID)))
        self.enterContext(patch.object(efi.sys, "argv", ["prism-efi"]))

    def test_normal_shim_for_drivers(self):
        with patch.object(efi, "output", return_value=ENTRY) as query:
            efi.enrollment_next(efi.ESP)
            query.assert_called_once_with("efibootmgr", "-v")
        self.assertFalse((efi.ESP / "EFI/prismos-mok").exists())
        with patch.object(efi, "output", return_value=OTHER), self.assertRaises(ValueError):
            efi.enrollment_next(efi.ESP)

    def test_no_removable_or_silent_registration_failure(self):
        with patch.object(efi.subprocess, "run") as run, patch.object(
                efi, "register", side_effect=ValueError("missing")):
            with self.assertRaisesRegex(ValueError, "missing"):
                efi.main()
            self.assertNotIn("--force-extra-removable", run.call_args_list[0].args[0])
            self.assertFalse((efi.ESP / "EFI/BOOT").exists())


class TestFallback(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        root = Path(tmp.name)
        vendor = root / "EFI/prismos"
        vendor.mkdir(parents=True)
        self.boot = root / "EFI/BOOT"
        self.boot.mkdir()
        for name in ("shimx64.efi", "grubx64.efi", "grub.cfg"):
            (vendor / name).write_text(name)
            (self.boot / ("BOOTX64.EFI" if name.startswith("shim") else name)).write_text(name)
        self.enterContext(patch.multiple(efi, ESP=root, VENDOR=vendor, EFIVARS=root))
        self.enterContext(patch.object(efi, "partition", return_value=("/dev/vda", "7", GUID)))
        self.var = root / f"Boot0004-{efi.GLOBAL}"
        self.var.write_bytes(option("UEFI OS", efi.FALLBACK))
        (root / f"Boot000A-{efi.GLOBAL}").write_bytes(option(efi.LABEL, efi.LOADER))
        (root / f"BootCurrent-{efi.GLOBAL}").write_bytes(struct.pack("<IH", 6, 10))
        self.order = root / f"BootOrder-{efi.GLOBAL}"
        self.order.write_bytes(struct.pack("<IHH", 7, 10, 4))

    def test_visibility_only(self):
        original, order = self.var.read_bytes(), self.order.read_bytes()
        efi.fallback_visibility("--check-fallback")
        self.assertEqual(self.var.read_bytes(), original)
        for _ in range(2):
            efi.fallback_visibility("--hide-fallback")
            self.assertEqual(self.var.read_bytes(), original[:4] + b"\x09" + original[5:])
            self.assertEqual(self.order.read_bytes(), order)
        self.order.unlink()  # Recovery must work even if the primary was lost.
        efi.fallback_visibility("--show-fallback")
        self.assertEqual(self.var.read_bytes(), original)

    def test_foreign_or_ambiguous(self):
        for raw in (option("Windows Boot Manager", efi.FALLBACK),
                    option("UEFI OS", efi.FALLBACK, "aaaaaaaa-eeee-aaaa-bbbb-0123456789ab"),
                    option("UEFI OS", efi.LOADER), b"broken"):
            self.var.write_bytes(raw)
            with self.assertRaises(ValueError):
                efi.fallback_visibility("--hide-fallback")
            self.assertEqual(raw, self.var.read_bytes())
        self.var.unlink()
        with self.assertRaises(ValueError):
            efi.fallback_visibility("--hide-fallback")
        self.assertFalse(self.var.exists())

    def test_different_fallback(self):
        (self.boot / "grub.cfg").write_text("another OS")
        with self.assertRaises(ValueError):
            efi.fallback_visibility("--hide-fallback")
        self.assertEqual(self.var.read_bytes()[4], 1)

    def test_primary_missing_from_order(self):
        self.order.write_bytes(struct.pack("<IH", 7, 4))
        with self.assertRaises(ValueError):
            efi.fallback_visibility("--hide-fallback")
        self.assertEqual(self.var.read_bytes()[4], 1)


class TestPrismEFI(unittest.TestCase):
    def test_enrollment_uses_only_bootnext(self):
        request = rf"Boot000C* Prism Enrollment  HD(7,GPT,{GUID},0x1,0x2)/\EFI\prismos-mok\shimx64.efi"
        for reuse in (False, True):
            with self.subTest(reuse=reuse), tempfile.TemporaryDirectory() as tmp:
                esp = Path(tmp)
                src = esp / "EFI/prismos"
                src.mkdir(parents=True)
                for name in ("shimx64.efi", "mmx64.efi", "grubx64.efi", "grub.cfg"):
                    (src / name).write_text(name)
                responses = [request] if reuse else [OTHER, "", request]
                with patch.object(efi.os.path, "ismount", return_value=True), \
                        patch.object(efi, "partition", return_value=("/dev/vda", "7", GUID)), \
                        patch.object(efi, "output", side_effect=responses + ["", "BootNext: 000C"]) as cmd:
                    efi.enrollment_next(esp)
                commands = [call.args[1] for call in cmd.call_args_list if len(call.args) > 1]
                self.assertEqual(commands.count("--create-only"), int(not reuse))
                self.assertNotIn("--bootorder", commands)
                cmd.assert_any_call("efibootmgr", "--bootnext", "000C")
                dest = esp / "EFI/prismos-mok"
                self.assertEqual((dest / "shimx64.efi").read_bytes(), (src / "shimx64.efi").read_bytes())
                self.assertTrue((dest / "grub.cfg").read_text().startswith("set prismos_mok_pending=1"))
                self.assertEqual((src / "grub.cfg").read_text(), "grub.cfg")

    def test_preserve_foreign_bootnext(self):
        with patch.object(efi.os.path, "ismount", return_value=True), \
                patch.object(efi, "partition", return_value=("/dev/vda", "7", GUID)), \
                patch.object(efi, "output", return_value="BootNext: 0003") as cmd:
            with self.assertRaises(ValueError):
                efi.enrollment_next(Path("/test"))
            cmd.assert_called_once_with("efibootmgr", "-v")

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
