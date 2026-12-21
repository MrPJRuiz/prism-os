"""Exercise the offline scheduler against the system time zone database."""
from datetime import datetime, timezone
from pathlib import Path
import runpy
import unittest
from zoneinfo import ZoneInfo

sun = runpy.run_path(str(Path(__file__).resolve().parents[1] /
                         "packages/prismos-branding/files/libexec/prism-sun"))


class Solar(unittest.TestCase):
    def test_seasons(self):
        city = "America/New_York"
        place = sun["coordinates"](city)
        for month, rise, setting in [(6, 325, 1231), (12, 436, 992)]:
            day = datetime(2026, month, 21, tzinfo=timezone.utc).timestamp() // 86400
            events = sun["day_events"](day, *place)
            self.assertEqual([name for _, name in events], ["dawn", "day", "sunset", "night"])
            for i, target in [(0, rise), (2, setting)]:
                local = datetime.fromtimestamp((events[i][0] + events[i+1][0]) / 2, ZoneInfo(city))
                self.assertAlmostEqual(local.hour * 60 + local.minute, target, delta=6)

    def test_polar(self):
        for month, name in [(6, "day"), (12, "night")]:
            now = datetime(2026, month, 21, tzinfo=timezone.utc).timestamp()
            events = sun["schedule"](now, (78, 15)).split()
            self.assertEqual({entry.split(":")[1] for entry in events}, {name})

    def test_unknown(self):
        self.assertEqual(sun["schedule"](0, sun["coordinates"]("Etc/UTC")), "")


if __name__ == "__main__":
    unittest.main()
