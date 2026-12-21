"""Local fixtures for computers with different devices and game libraries."""
import json
import os
from pathlib import Path
import sqlite3
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "data"))
import hardware_tools as hw
import steam_presets as steam


class Centers(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.home = Path(directory.name)
        env = patch.dict(os.environ, HOME=directory.name, XDG_STATE_HOME="", XDG_CONFIG_HOME="", XDG_DATA_HOME="")
        env.start()
        self.addCleanup(env.stop)

    def put(self, name, data):
        path = self.home / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(data)
        return path

    @patch.object(hw, "query", return_value="")
    def test_minimal_system(self, _):
        items = hw.inventory(self.home, self.home)
        self.assertEqual([i["title"] for i in items], ["Processor", "Kernel"])
        self.assertEqual(steam.library()["games"], [])

    @patch.object(hw, "query", return_value="0000:03:00.0 VGA compatible controller: Example")
    def test_pci_and_privacy(self, _):
        self.put("class/dmi/id/board_name", "Board")
        self.put("class/dmi/id/board_serial", "PRIVATE")
        self.put("meminfo", "MemTotal: 1048576 kB\nMemAvailable: 524288 kB\n")
        for name, value in {"class":"0x030000", "current_link_speed":"8.0 GT/s", "current_link_width":"8",
                            "mem_info_vram_total":"4294967296"}.items():
            self.put("bus/pci/devices/0000:03:00.0/" + name, value)
        text = str(hw.inventory(self.home, self.home))
        for value in ["Board", "Example", "4.0 GiB VRAM", "1.0 GiB usable", "PCIe ×8"]:
            self.assertIn(value, text)
        self.assertNotIn("PRIVATE", text)

    def test_local_launchers(self):
        self.put(".local/share/Steam/steamapps/appmanifest_42.acf", '"AppState" { "appid" "42" "name" "One" }')
        self.put(".local/share/Steam/config/config.vdf", '"InstallConfigStore" { "Software" { "Valve" { "Steam" { "CompatToolMapping" { "42" { "name" "proton_experimental" } } } } } }')
        self.put(".local/share/Steam/appcache/librarycache/42/header.jpg", "test")
        self.put(".config/heroic/legendaryConfig/legendary/installed.json", '{"game":{"title":"Two"}}')
        self.put(".config/heroic/gog_store/installed.json", "{")
        db = sqlite3.connect(self.put(".local/share/lutris/pga.db", ""))
        db.execute("CREATE TABLE games(name,runner,installed)")
        db.execute("INSERT INTO games VALUES ('Three','wine',1), ('Gone','wine',0)")
        db.commit()
        db.close()
        entries = steam.library()["games"]
        self.assertEqual([g["source"] for g in entries], ["Steam", "Lutris", "Heroic"])
        self.assertEqual(entries[0]["detail"], "proton_experimental")
        self.assertTrue(entries[0]["art"].endswith("/42/header.jpg"))

    def test_log_and_launch_validation(self):
        option = "MANGOHUD=1 " + steam.recording("42") + " %command%"
        self.assertEqual(steam.merge(option, "", "42"), option)
        for other in [option.replace("42", "99"), option.replace("60,", "60;bad,")]:
            with self.assertRaises(ValueError):
                steam.merge(other, "", "42")
        self.put(".local/state/prism/game-logs/42/test.csv", "os,cpu\nfoo,bar\nfps,frametime\n60,16\n40,25\nbad,2\n")
        run = steam.library()["runs"][0]
        self.assertEqual((run["fps"], run["ms"], run["p99"]), (50, 20.5, 25))
