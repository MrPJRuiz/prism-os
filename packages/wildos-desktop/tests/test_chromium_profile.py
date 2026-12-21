import json
from pathlib import Path
import runpy
import tempfile
import unittest

seed = runpy.run_path(str(Path(__file__).resolve().parents[1] /
                          "files/prism-chromium-profile"))["seed"]


class ChromiumProfile(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.state = self.root / "Local State"
        self.prefs = self.root / "Default/Preferences"
        self.avatar = self.root / "Avatars/avatar_origami_cat.png"

    def test_once(self):
        seed(self.root, "José", b"picture")
        seed(self.root, "Other", b"new")
        self.assertTrue((self.root / "First Run").exists())
        self.assertEqual(self.avatar.read_bytes(), b"picture")
        self.assertEqual(json.loads(self.prefs.read_bytes())["profile"]["name"], "José")
        entry = json.loads(self.state.read_bytes())["profile"]["info_cache"]["Default"]
        self.assertEqual(entry["name"], "José")
        self.assertFalse(entry["is_using_default_avatar"])

    def test_missing_picture(self):
        seed(self.root, "Sam", None)
        self.assertNotIn("avatar_index", json.loads(self.prefs.read_bytes())["profile"])

    def test_running(self):
        (self.root / "SingletonLock").symlink_to("host-1234")
        seed(self.root, "Sam", None)
        self.assertFalse(self.state.exists())

    def test_work_repair_is_explicit_and_restricted(self):
        seed(self.root, "Your Chromium", None)
        prefs = {"profile": {"name": "Your Chromium", "avatar_index": 26}, "keep": 42}
        self.prefs.write_text(json.dumps(prefs))
        entry = {"name": "Work", "is_using_default_avatar": True}
        for cache in ({"Default": dict(entry, gaia_id="123")},
                      {"Default": dict(entry, name="Personal")},
                      {"Default": entry, "Profile 1": {}}, {"Default": entry}):
            original = json.dumps({"profile": {"info_cache": cache}})
            self.state.write_text(original)
            seed(self.root, "Sam", b"picture")
            self.assertEqual(self.state.read_text(), original)
            seed(self.root, "Sam", b"picture", adopt=True)
            if cache != {"Default": entry}:
                self.assertEqual(self.state.read_text(), original)
                self.assertFalse(self.avatar.exists())
        self.assertEqual(json.loads(self.prefs.read_text())["keep"], 42)
        self.assertEqual(json.loads(self.prefs.read_text())["profile"]["name"], "Sam")
