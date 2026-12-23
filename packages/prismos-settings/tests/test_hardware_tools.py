"""Offline checks. Never change a host connection or run maintenance."""
import sys
from pathlib import Path
from types import SimpleNamespace
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "data"))
import hardware_tools as tools


class HardwareToolsTest(unittest.TestCase):
    @patch.object(tools, "query", return_value="")
    @patch.object(tools.Path, "glob", return_value=[])
    def test_monitor_uses_prism_task_manager(self, glob, query):
        for probe in (tools.gaming, tools.power):
            for app in ("prismos-taskmanager", "plasma-systemmonitor", None):
                with self.subTest(probe=probe.__name__, app=app), patch.object(
                        tools.shutil, "which", side_effect=lambda name: name if name == app else None):
                    self.assertEqual(probe()["monitor"], app == "prismos-taskmanager")

    def setUp(self):
        self.key = "802-3-ethernet.wake-on-lan"
        self.info = {"rows": [tools.row("Wake", "", key=self.key, target="active",
                                       choices={"default": "Default", "magic": "Magic packet"})]}

    @patch.object(tools, "command")
    def test_revalidate_selection(self, run):
        for key, uuid, choice in [(self.key, "gone", "magic"), (self.key, "active", "bad"),
                                  ("802-11-wireless.powersave", "active", "magic")]:
            with self.assertRaises(ValueError):
                tools.perform(self.info, "network", key, uuid, choice)
        run.assert_not_called()

    @patch.object(tools, "command", return_value=SimpleNamespace(returncode=0))
    def test_only_edit_matching_profile_without_disconnect(self, run):
        tools.perform(self.info, "network", self.key, "active", "magic")
        run.assert_called_once_with("nmcli", "connection", "modify", "uuid", "active",
                                    self.key, "magic", timeout=30)

    @patch.object(tools, "command")
    def test_missing_services(self, run):
        for action in ["trim", "firmware"]:
            with self.assertRaises(ValueError):
                tools.perform({"trim": False, "firmware": False}, "storage", action, "", "")
        run.assert_not_called()

    @patch.object(tools.shutil, "disk_usage", return_value=SimpleNamespace(free=100))
    @patch.object(tools.tempfile, "TemporaryFile")
    def test_no_write_if_low_on_space(self, create, usage):
        with self.assertRaises(ValueError):
            tools.write_test("/tmp")
        create.assert_not_called()

    @patch.object(tools, "command")
    def test_reject_partial_download(self, run):
        run.return_value = SimpleNamespace(returncode=0, stdout="1024 6000")
        with self.assertRaises(ValueError):
            tools.perform({"download": True}, "network", "download", "", "")
        run.return_value = SimpleNamespace(returncode=0, stdout="25000000 125000000")
        self.assertIn("1000.0 Mbps", tools.perform({"download": True}, "network", "download", "", ""))

    def test_nvme_byte_and_unsupported_smart(self):
        class Byte(int):
            def __str__(self):
                return chr(self)

        service = "org.freedesktop.UDisks2"
        devices = {
            "/a": {service + ".Drive": {"Model": "SSD", "Size": 10**9},
                   service + ".NVMe.Controller": {"SmartUpdated": 10, "SmartTemperature": 303}},
            "/b": {service + ".Drive": {"Model": "USB", "Size": 10**9}},
        }
        obj = SimpleNamespace(GetManagedObjects=lambda **kw: devices,
                              SmartGetAttributes=lambda *a, **kw: {"percent_used": Byte(35)})
        dbus = SimpleNamespace(SystemBus=lambda: SimpleNamespace(get_object=lambda *a: obj),
                               Interface=lambda o, name: o, Boolean=bool)
        with patch.dict(sys.modules, {"dbus": dbus}):
            drives = tools.drive_health()
        self.assertEqual(drives[0]["reportedAt"], 10)
        self.assertIn("35% estimated life used", drives[0]["description"])
        self.assertIn("No SMART report", drives[1]["description"])


if __name__ == "__main__":
    unittest.main()
