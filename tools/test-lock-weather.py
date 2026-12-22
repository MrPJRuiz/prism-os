"""Offline tests for the pre-login weather worker. No location or network access."""
import runpy
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import Mock, patch

worker = runpy.run_path(str(Path(__file__).resolve().parents[1] /
                            "packages/prismos-branding/files/libexec/prism-lock-weather"))
Weather = worker["Weather"]
locate = worker["locate"]
report = worker["report"]


class Location(unittest.TestCase):
    def test_gps_wins(self):
        fetch = Mock()
        self.assertEqual(locate(fetch, lambda: (35.123, -80.321)), (35.123, -80.321, ""))
        fetch.assert_not_called()

    def test_ip_fallback(self):
        fetch = Mock(return_value={"loc": "35.01,-80.02", "city": "A Town"})
        self.assertEqual(locate(fetch, Mock(side_effect=OSError)), (35.01, -80.02, "A Town"))
        fetch.return_value = {"loc": "nan,90"}
        with self.assertRaises(ValueError):
            locate(fetch, lambda: None)

    def test_observation(self):
        observation = {"time": int(time.time()), "temperature_2m": 3.3, "is_day": 0, "weather_code": 2}
        fetch = Mock(return_value={"current": observation})
        self.assertIn("celsius=3.3", report((35.123456, -80.321123, ""), fetch))
        self.assertIn("latitude=35.12&longitude=-80.32&", fetch.call_args.args[0])
        observation["time"] -= 7200
        with self.assertRaises(ValueError):
            report((35, -80, ""), fetch)


class Connectivity(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name) / "current.ini"
        self.service = Weather(self.path)
        self.network = Mock(return_value=("wired", True))
        self.enabled = Mock(return_value=True)
        self.report = Mock(return_value="fresh")
        self.probe = Mock()
        mocks = patch.dict(Weather.tick.__globals__, network=self.network, enabled=self.enabled,
                           report=self.report, locate=Mock(), probe=self.probe)
        mocks.start()
        self.addCleanup(mocks.stop)

    def test_boot_disconnect_reconnect(self):
        self.network.return_value = None
        self.service.tick()
        self.report.assert_not_called()
        self.network.return_value = ("wired", True)
        self.service.tick()
        self.assertEqual(self.path.read_text(), "fresh")
        self.network.return_value = None
        self.service.tick()
        self.assertFalse(self.path.exists())
        self.network.return_value = ("wifi", False)
        self.service.tick()
        self.assertEqual(self.report.call_count, 2)

    def test_network_changes_during_request(self):
        self.network.side_effect = [("wired", True), ("wifi", True)]
        self.service.tick()
        self.assertFalse(self.path.exists())

    def test_failed_probe_hides_weather(self):
        self.service.tick()
        self.probe.side_effect = TimeoutError
        self.service.probe_at = 0
        self.service.tick()
        self.assertFalse(self.path.exists())

    def test_disabled(self):
        self.service.tick()
        self.enabled.return_value = False
        self.service.tick()
        self.assertFalse(self.path.exists())
        self.report.assert_called_once()

    def test_failed_refresh(self):
        self.service.tick()
        self.report.side_effect = ValueError
        self.service.refresh_at = 0
        self.service.tick()
        self.assertFalse(self.path.exists())


if __name__ == "__main__":
    unittest.main()
