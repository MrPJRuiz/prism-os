"""Disk selection must retain the resize guard without a global startup warning."""
import contextlib
import io
import json
import runpy
import unittest
from pathlib import Path
from unittest.mock import patch

files = Path(__file__).parents[1] / "files"
probe = runpy.run_path(str(files / "libexec/check-computer"))


class Startup(unittest.TestCase):
    def check(self, states):
        disks = []
        for i in range(len(states)):
            node = "/dev/nvme%dn1" % i
            disks.append(dict(name=node, type="disk", children=[
                dict(type="part", name=node+"p1", fstype="ntfs", size=200*10**9)]))
        out = io.StringIO()
        with patch.dict(probe["main"].__globals__, live_medium=lambda: "",
                        run=lambda *a: type("Scan", (), dict(returncode=0, stdout=json.dumps({"blockdevices": disks}))),
                        ntfs_state=lambda n: states[int(n[9])], ntfs_free=lambda n: 100*10**9,
                        power=lambda: "mains"), contextlib.redirect_stdout(out):
            probe["main"]()
        return json.loads(out.getvalue())

    def test_affected_disks_and_rescan(self):
        scan = self.check([0, 14, 14])
        self.assertEqual(scan["alongsideBlocked"], "faststartup")
        fast = next(c for c in scan["checks"] if c["id"] == "faststartup")
        self.assertEqual(fast["disks"], ["/dev/nvme1n1", "/dev/nvme2n1"])
        self.assertEqual(self.check([0, 0, 0])["alongsideBlocked"], "")

    def test_dirty_volume_is_still_reported(self):
        self.assertEqual(self.check([14, 15])["alongsideBlocked"], "dirty")


if __name__ == "__main__":
    unittest.main()
