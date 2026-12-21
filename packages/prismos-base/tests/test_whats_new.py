import json
import runpy
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch


class ReleaseNotes(unittest.TestCase):
    def setUp(self):
        files = Path(__file__).resolve().parents[1] / "files"
        self.run_notice = runpy.run_path(str(files / "prism-whats-new"))["run"]
        self.notes = files / "notes.json"
        self.build = json.loads(self.notes.read_bytes())["builds"][0]["build"]
        self.assertIn(f"+r{self.build})", (files.parent / "debian/changelog").read_text().splitlines()[0])
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.cache = Path(folder.name) / "cache/notes.json"
        self.state = Path(folder.name) / "state"
        self.args = (self.notes, self.cache, self.state)

    def test_offline_and_pending(self):
        self.run_notice(*self.args, seed_only=True)
        self.assertEqual(self.cache.read_bytes(), self.notes.read_bytes())
        pending = json.dumps({"builds": [{"build": self.build + 1}]})
        self.cache.write_text(pending)
        self.run_notice(*self.args, seed_only=True)
        self.assertEqual(self.cache.read_text(), pending)

    @patch("subprocess.run")
    def test_once_and_open(self, run):
        answers = {"kreadconfig6": "0", "notify-send": "open"}
        run.side_effect = lambda cmd, **kw: SimpleNamespace(returncode=0, stdout=answers.get(cmd[0], ""))
        self.run_notice(*self.args)
        self.run_notice(*self.args)
        calls = [call.args[0] for call in run.call_args_list]
        self.assertEqual(sum(cmd[0] == "notify-send" for cmd in calls), 1)
        self.assertEqual(calls[-1], ["prismos-settings", "--page", "whatsnew"])

    @patch("subprocess.run")
    def test_already_read(self, run):
        run.return_value.stdout = str(self.build)
        self.run_notice(*self.args)
        self.assertEqual(run.call_count, 1)
        self.assertEqual(run.call_args.args[0][0], "kreadconfig6")
