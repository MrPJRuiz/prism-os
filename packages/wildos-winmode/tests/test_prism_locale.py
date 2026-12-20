"""Exercise Prism defaults and the Windows Setup answer file without a licence or network."""
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest
from unittest.mock import patch
from xml.etree import ElementTree as ET

from winmode import config, msdl, setup


class PrismLocale(unittest.TestCase):
    def host(self, lang="", layout="", tz=""):
        with patch.object(setup, "read_kv", return_value={"LANG": lang, "XKBLAYOUT": layout}), \
                patch.object(setup.subprocess, "run", return_value=SimpleNamespace(stdout=tz)), \
                patch.object(setup.os.path, "realpath", return_value="/etc/localtime"):
            return setup.host_locale()

    def test_defaults(self):
        for lang in ("", "C.UTF-8", "en_US.UTF-8"):
            self.assertEqual(self.host(lang), ("en-US", "0409:00000409", "Eastern Standard Time"))
        self.assertEqual(msdl.language_name(None), "English")
        self.assertEqual(msdl.language_name("en_US.UTF-8"), "English")

    def test_overrides(self):
        self.assertEqual(self.host("en_GB.UTF-8", "gb", "Europe/London"),
                         ("en-GB", "0809:00000809", "GMT Standard Time"))
        self.assertEqual(msdl.language_name("en-GB"), "English International")
        self.assertEqual(self.host("en_US.UTF-8", "us", "America/Los_Angeles")[2], "Pacific Standard Time")
        self.assertEqual(self.host("fr_FR.UTF-8", "fr", "Etc/UTC"), ("fr-FR", "040c:0000040c", "UTC"))

    def test_windows_and_office(self):
        svc = SimpleNamespace(cfg=config.DEFAULTS, state={}, save_state=lambda: None,
                              new_guest_password=lambda: "TestOnly")
        templates = Path(__file__).resolve().parents[1] / "data" / "templates"
        with TemporaryDirectory() as work, patch.object(setup, "TEMPLATES", templates), \
                patch.object(setup, "SECRETS", work), patch.object(setup, "host_locale", return_value=self.host()):
            Path(work, "key").touch()
            lang = setup.Setup(svc).answer_file(work)
            root = ET.parse(Path(work, "autounattend.xml"))
            for field, value, count in [("InputLocale", "0409:00000409", 2), ("SystemLocale", "en-US", 2),
                                        ("UserLocale", "en-US", 2), ("UILanguage", "en-US", 3),
                                        ("TimeZone", "Eastern Standard Time", 1)]:
                self.assertEqual([e.text for e in root.findall(".//{*}" + field)], [value] * count)
            self.assertIn('Language ID="en-us"', setup.office_config("personal", lang))
