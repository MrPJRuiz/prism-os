"""Check the GRUB menu with multiple installed and archived kernels."""
import contextlib
import io
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch


class RestoreMenu(unittest.TestCase):
    def test_shared_policy(self):
        source = Path(__file__).parents[1] / "files/restore-points-menu"
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "index.json").write_text(json.dumps({"points": [
                dict(id=i, label="Before update", time=100, kernels=[str(i)])
                for i in range(1, 13)
            ]}))
            for i in range(1, 13):
                folder = root / "boot"
                if i % 2:
                    folder = folder / "prismos-restore" / str(i)
                folder.mkdir(parents=True, exist_ok=True)
                (folder / f"vmlinuz-{i}").touch()
                (folder / f"initrd.img-{i}").touch()
            script = source.read_text().replace("/.snapshots/index.json", str(root / "index.json"))
            script = script.replace('"/boot', '"' + tmp + '/boot')
            output = io.StringIO()
            policy = "quiet splash lockdown=integrity"
            with patch.object(sys, "argv", [str(source), "/boot", "test-root", policy]), contextlib.redirect_stdout(output):
                exec(compile(script, str(source), "exec"), {})
            menu = output.getvalue()
            self.assertEqual(menu.count(policy), 1)
            self.assertIn("root=UUID=test-root rootflags=subvol=@snapshots/$2/snapshot ro prismos.snapshot=$2", menu)
            for i in range(1, 13):
                prefix = f"/boot/prismos-restore/{i}" if i % 2 else "/boot"
                self.assertIn(f"prismos_restore_boot {prefix}/vmlinuz-{i} {i} {prefix}/initrd.img-{i}", menu)
            if shutil.which("grub-script-check"):
                subprocess.run(["grub-script-check"], input=menu, text=True, check=True)
