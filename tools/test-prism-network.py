"""Offline tests for connection trust and DNS test handling."""
from pathlib import Path
import struct
import sys
import unittest
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "packages/prismos-settings/data"))
import prism_network as net
import prism_dns as dns


class Trust(unittest.TestCase):
    wired = dict(uuid="wired", type="802-3-ethernet", device="eth0", gateways=["192.168.1.1"])
    wifi = dict(uuid="11111111-1111-1111-1111-111111111111", type="802-11-wireless",
                name="Cafe <guest>", device="wlan0", trust="")

    @patch.object(net, "read", return_value={"router": "aa:bb:cc:dd:ee:ff", "gateway": "192.168.1.1"})
    @patch.object(Path, "exists", return_value=True)
    @patch.object(net, "router_mac", return_value="aa:bb:cc:dd:ee:ff")
    def test_installer_lan(self, mac, exists, read):
        decisions = {}
        net.apply_install_lan(decisions, [self.wired, self.wifi])
        self.assertEqual(decisions, {"wired": "home"})
        public = {"wired": "public"}
        net.apply_install_lan(public, [self.wired])
        self.assertEqual(public["wired"], "public")
        for link in (dict(self.wired, shared=True), dict(self.wired, gateways=["8.8.8.8"]),
                     dict(self.wired, type="bridge"), dict(self.wired, gateways=[])):
            self.assertIsNone(net.identify(link))
        mac.return_value = "aa:bb:cc:dd:ee:ee"
        other = {}
        net.apply_install_lan(other, [self.wired])
        self.assertEqual(other, {})

    @patch.object(net, "read")
    def test_ask_only_for_undecided_wifi(self, read):
        state = dict(loaded=True, enabled=True, networks=[self.wifi, self.wired])
        read.return_value = state
        self.assertEqual(net.pending_wifi(), {self.wifi["uuid"]: self.wifi["name"]})
        for change in (dict(shared=True), dict(trust="public"), dict(trust="home")):
            state["networks"] = [dict(self.wifi, **change)]
            self.assertFalse(net.pending_wifi())

    @patch.object(net, "pending_wifi")
    @patch.object(net.subprocess, "run")
    def test_prompt(self, run, pending):
        uuid, name = self.wifi["uuid"], self.wifi["name"]
        for answer, code, choice in [("Home", 1, "home"), ("", 0, "public"), ("", 1, None)]:
            run.reset_mock()
            pending.return_value = {uuid: name}
            run.side_effect = [Mock(stdout=answer, returncode=code), Mock(returncode=0)]
            net.ask(uuid, name)
            if choice:
                run.assert_called_with(["pkexec", net.HELPER, "trust-wifi", uuid, choice])
            else:
                run.assert_called_once()
        run.reset_mock()
        pending.return_value = {}
        run.side_effect = [Mock(stdout="Home", returncode=1)]
        net.ask(uuid, name)
        run.assert_called_once()


class Lookup(unittest.TestCase):
    def test_wrong_transaction_rejected(self):
        stream = Mock()
        packet = struct.pack("!6H", 2, 0x8180, 1, 1, 0, 0)
        stream.recv.side_effect = [struct.pack("!H", len(packet)), packet]
        with patch.object(dns.secrets, "randbits", return_value=1), self.assertRaises(ValueError):
            dns.lookup(stream, "example.org")

    @patch.object(dns, "probe", side_effect=lambda endpoint: {"ms": 4} if endpoint == "v6" else {})
    def test_partial_connectivity(self, probe):
        results = dns.measure(["one", "v4", "v6", "two", "no", "route"])
        self.assertEqual(results, {"one": {"ms": 4}, "two": {}})


if __name__ == "__main__":
    unittest.main()
