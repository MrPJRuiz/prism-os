"""Check a default US Prism installation with the Windows Mode runtime installed.

Run as a normal user. The test uses temporary files, no licence and no Windows VM.
An optional argument points to a saved Microsoft Windows 11 download page.
"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path
from types import SimpleNamespace
from xml.etree import ElementTree as ET

sys.path.insert(0, "/usr/lib/prismos/winmode")
from winmode import config, msdl, setup  # noqa: E402


def check():
    lang, keyboard, tz = setup.host_locale()
    media = msdl.language_name(lang)
    assert (lang, keyboard, tz, media) == ("en-US", "0409:00000409", "Eastern Standard Time", "English")
    print("Prism OS   | Windows Mode setup verification")
    print("Microsoft  |", media, "64-bit")
    if len(sys.argv) > 1:
        table = dict(msdl.checksums(Path(sys.argv[1]).read_text()))
        assert table[media + " 64-bit"] != table["English International 64-bit"]
        print("Media     | US and UK checksums are distinct")
    with tempfile.TemporaryDirectory() as tmp:
        setup.CACHE = setup.SECRETS = tmp
        setup.PAYLOAD = str(Path(tmp, "test.iso"))
        Path(tmp, "key").touch()
        svc = SimpleNamespace(cfg=config.DEFAULTS, state={}, save_state=lambda: None,
                              new_guest_password=lambda: "TestOnly")
        setup.Setup(svc).payload()
        dest = Path(tmp, "extracted")
        subprocess.run(["xorriso", "-osirrox", "on", "-indev", setup.PAYLOAD, "-extract", "/", str(dest)],
                       check=True, capture_output=True)
        xml = ET.parse(dest / "autounattend.xml")
        for field, expected, n in [("UILanguage", lang, 3), ("SystemLocale", lang, 2),
                                   ("UserLocale", lang, 2), ("InputLocale", keyboard, 2), ("TimeZone", tz, 1)]:
            values = [e.text for e in xml.findall(".//{*}" + field)]
            assert values == [expected] * n, (field, values)
            print(f"{field:15} {expected}")
        guest = dest / "prismos"
        options = json.loads((guest / "settings.json").read_text())
        assert not options["existing"] and options["language"] == lang
        assert "Set-WinHomeLocation -GeoId 244" in (guest / "setup.ps1").read_text()
        assert 'Language ID="en-us"' in (guest / "office.xml").read_text()
        print("Region         United States (GeoID 244)")
        print("Office         en-us")
        print("PASS  |  Generated and checked the Windows Setup ISO")


if __name__ == "__main__":
    check()
