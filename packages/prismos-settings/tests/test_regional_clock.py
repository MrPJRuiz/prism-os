"""Exercise Settings' QML formatter with changing PrismOS.UI preferences."""

import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


class RegionalClock(unittest.TestCase):
    def test_live_preferences(self):
        runner = shutil.which("qmltestrunner6") or "/usr/lib/qt6/bin/qmltestrunner"
        if not Path(runner).is_file():
            self.skipTest("Qt 6 Quick Test is unavailable")
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            shutil.copy(Path(__file__).resolve().parents[1] / "qml/components/Format.qml", root)
            (root / "qmldir").write_text("singleton Format 1.0 Format.qml\n")
            ui = root / "PrismOS/UI"
            ui.mkdir(parents=True)
            (ui / "qmldir").write_text("module PrismOS.UI\nsingleton RegionFormat 1.0 RegionFormat.qml\n"
                                       "singleton TimeFormat 1.0 TimeFormat.qml\n")
            singleton = "pragma Singleton\nimport QtQuick\nQtObject {\n"
            (ui / "RegionFormat.qml").write_text(singleton + 'property string time: "en_US"\n}\n')
            (ui / "TimeFormat.qml").write_text(singleton + 'property string shortFormat: "h:mm AP"\n'
                                              'property string secondsFormat: "h:mm:ss AP"\n}\n')
            (root / "tst_clock.qml").write_text("""
import QtQuick
import QtTest
import PrismOS.UI as UI
import "."
TestCase {
    name: "SettingsClock"
    function test_change() {
        const date = new Date(2026, 11, 23, 17, 3, 4);
        compare(Format.shortDate(date), "12/23/2026");
        compare(Format.time(date), "5:03 PM");
        compare(Format.time(date, true), "5:03:04 PM");
        UI.TimeFormat.shortFormat = "HH:mm";
        compare(Format.time(date), "17:03");
        UI.RegionFormat.time = "en_GB";
        compare(Format.shortDate(date), "23/12/2026");
        UI.RegionFormat.time = "de_DE";
        compare(Format.shortDate(date), "23.12.2026");
        UI.RegionFormat.time = "ja_JP";
        compare(Format.shortDate(date), "2026/12/23");
    }
}
""")
            subprocess.run([runner, "-import", ".", "-input", "tst_clock.qml"], cwd=root,
                           env=dict(os.environ, QT_QPA_PLATFORM="offscreen"), check=True)


if __name__ == "__main__":
    unittest.main()
