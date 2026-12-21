"""Offline regression checks for the session launcher helper."""
import runpy
import subprocess
import unittest
from pathlib import Path
from unittest.mock import patch


helper = runpy.run_path(str(Path(__file__).resolve().parents[1] /
                           "packages/prismos-desktop/files/chromium-scale/chromium-scale"))
parse = helper["kwin_scale"]
detect = helper["scale_below_one"]


class ScaleTest(unittest.TestCase):
    def test_multiple_outputs(self):
        report = ("Number of Screens: 2\nScreen 0:\nEnabled: 1\nScale: 1.25\n"
                  "Screen 1:\nEnabled: 1\nScale: 0.75\n")
        self.assertIs(parse(report), True)
        self.assertIs(parse(report.replace("Enabled: 1\nScale: 0", "Enabled: 0\nScale: 0")), False)
        self.assertIsNone(parse(report.split("Screen 1:")[0]))
        self.assertIsNone(parse(report.replace("0.75", "invalid")))
        self.assertIsNone(parse(report.replace("Enabled: 1", "Enabled: 0")))

    @patch.dict("os.environ", PRISMOS_CHROMIUM_SCALE_BELOW="")
    @patch("subprocess.run")
    def test_bounded_fallback(self, run):
        timeout = subprocess.TimeoutExpired("qdbus6", 1)
        valid = '{"outputs":[{"enabled":true,"connected":true,"scale":1}]}'
        for output, expected in [(valid, False), ('{"outputs":[]}', None), ("{}", None)]:
            run.side_effect = [timeout, subprocess.CompletedProcess([], 0, stdout=output)]
            self.assertIs(detect(), expected)
        run.side_effect = timeout
        self.assertIsNone(detect())
        self.assertTrue(all(0 < c.kwargs["timeout"] <= 2 for c in run.call_args_list))


if __name__ == "__main__":
    unittest.main()
