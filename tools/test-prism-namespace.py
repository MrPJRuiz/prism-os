"""Run with python3 -B tools/test-prism-namespace.py from a clean checkout."""
from contextlib import redirect_stderr, redirect_stdout
from io import StringIO
from pathlib import Path
import re
import runpy
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
PACKAGES = ROOT / "packages"
audit = runpy.run_path(str(ROOT / "tools/check-prism-namespace.py"))


class NamespaceTests(unittest.TestCase):
    def test_package_identity(self):
        binaries = set()
        for folder in sorted(PACKAGES.glob("*/debian")):
            name = folder.parent.name
            with self.subTest(name):
                self.assertTrue(name.startswith("prismos-"))
                control = (folder / "control").read_text()
                self.assertEqual(control.splitlines()[0], "Source: " + name)
                self.assertTrue((folder / "changelog").read_text().startswith(name + " ("))
                names = re.findall(r"^Package: (\S+)", control, re.M)
                self.assertIn(name, names)
                for binary in names:
                    self.assertTrue(binary.startswith("prismos-"), binary)
                    self.assertNotIn(binary, binaries)
                    binaries.add(binary)
        self.assertIn("prismos-base", binaries)
        self.assertIn("prismos-installer", binaries)

    def test_installer_translations(self):
        root = PACKAGES / "prismos-installer"
        source = (root / "strings/en.ts").read_bytes()
        self.assertIn(b"Install Prism OS now?", source)
        self.assertFalse(audit["stale"](source))
        catalogs = list((root / "i18n").glob("prismos-installer_*.ts"))
        self.assertTrue(catalogs)
        for catalog in catalogs:
            self.assertFalse(audit["stale"](catalog.read_bytes()), catalog)

    def test_logo_copies(self):
        master = (ROOT / "branding/logo/prism-os-icon.svg").read_bytes()
        for project in ("prismos-welcome", "prismos-winmode/setup"):
            self.assertEqual((PACKAGES / project / "images/prism-os-icon.svg").read_bytes(), master)

    def test_scanner(self):
        old = "Wild" + "OS"
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            (base / old).mkdir()
            (base / "launcher").symlink_to("/opt/" + old)
            (base / "control").write_text("Package: " + old.lower() + "-desktop")
            (base / "catalog.qm").write_bytes(b"x" * (1024**2 - 4) + old.encode("utf-16-be"))
            (base / "guest.exe").write_bytes(old.encode("utf-16-le"))
            (base / "driver.patch").write_text(", ".join(map(repr, old.lower())))
            (base / "copyright").write_text("Copyright: 2026 " + old)
            with redirect_stderr(StringIO()), redirect_stdout(StringIO()):
                self.assertEqual(audit["check"](base, False), 6)


if __name__ == "__main__":
    unittest.main()
