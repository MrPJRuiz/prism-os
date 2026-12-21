"""Match installation Ethernet at firewall apply time and ask about new Wi-Fi in the session."""
import ipaddress
import json
from pathlib import Path
import re
import subprocess
import sys

STATE = Path("/run/prismos/firewall-state.json")
LAN = Path("/etc/prismos/install-lan.json")
HELPER = "/usr/libexec/prismos/settings-firewall"


def read(path):
    try:
        data = json.loads(path.read_text())
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def router_mac(dev, gateway):
    # A freshly activated link may not have populated its neighbour table.
    for attempt in range(2):
        result = subprocess.run(["ip", "-j", "neigh", "show", "to", gateway, "dev", dev],
                                capture_output=True, timeout=2, check=True)
        for row in json.loads(result.stdout):
            mac = row.get("lladdr", "").lower()
            if (re.fullmatch(r"[0-9a-f]{2}(:[0-9a-f]{2}){5}", mac)
                    and mac != "00:00:00:00:00:00" and not int(mac[:2], 16) & 1
                    and not {"FAILED", "INCOMPLETE"}.intersection(row.get("state", []))):
                return mac
        if not attempt:
            subprocess.run(["ping", "-I", dev, "-c1", "-W1", gateway],
                           capture_output=True, timeout=2)
    return ""


def identify(net):
    dev = net.get("device", "")
    if (net.get("type") != "802-3-ethernet" or net.get("shared") or
            not re.fullmatch(r"[a-zA-Z0-9_-]{1,15}", dev) or
            not Path("/sys/class/net", dev, "device").exists()):
        return None
    try:
        for gateway in net.get("gateways", []):
            ip = ipaddress.ip_address(gateway)
            if ip.version == 4 and not any(ip in ipaddress.ip_network(cidr) for cidr in
                                           ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16")):
                continue
            if ip.version == 6 and not ip.is_link_local:
                continue
            mac = router_mac(dev, gateway)
            if mac:
                return {"router": mac, "gateway": gateway}
    except (OSError, ValueError, subprocess.SubprocessError):
        pass
    return None


def capture(root):
    target = root / LAN.relative_to("/")
    if target.exists():
        return
    identities = [item for net in read(STATE).get("networks", [])
                  if net.get("trust") != "public" and (item := identify(net))]
    if len(identities) == 1:
        target.parent.mkdir(parents=True, exist_ok=True)
        with target.open("x") as f:
            json.dump(identities[0], f)


def apply_install_lan(choices, nets):
    saved = read(LAN)
    if saved:
        for net in nets:
            if net["uuid"] not in choices and identify(net) == saved:
                choices[net["uuid"]] = "home"


def pending_wifi():
    state = read(STATE)
    if not state.get("enabled") or not state.get("loaded"):
        return {}
    return {net["uuid"]: net["name"] for net in state.get("networks", [])
            if net.get("type") == "802-11-wireless" and not net.get("shared")
            and not net.get("trust") and re.fullmatch(r"[0-9a-fA-F-]{36}", net.get("uuid", ""))}


def ask(uuid, name):
    label = "".join(c for c in name if c.isprintable())[:64]
    result = subprocess.run(["zenity", "--question", "--no-markup", "--width=420",
                             "--title=Wi-Fi network type", "--ok-label=Public", "--cancel-label=Later",
                             "--extra-button=Home",
                             "--text=How should Prism treat “" + label + "”?\n\n"
                             "Home allows services you enable, including SSH and file sharing. "
                             "Choose Public on shared Wi-Fi. Access stays restricted until you decide."],
                            text=True, capture_output=True)
    choice = "home" if result.stdout.strip() == "Home" else "public" if result.returncode == 0 else ""
    if choice and pending_wifi().get(uuid) == name:
        saved = subprocess.run(["pkexec", HELPER, "trust-wifi", uuid, choice])
        if saved.returncode:
            subprocess.run(["zenity", "--error", "--text=Network type was not saved. Try again in Advanced network settings."])


def watch():
    from gi.repository import Gio, GLib
    seen = set()

    def check():
        networks = pending_wifi()
        seen.intersection_update(networks)
        for uuid, name in networks.items():
            if uuid not in seen:
                seen.add(uuid)
                ask(uuid, name)
        return False

    monitor = Gio.File.new_for_path(str(STATE)).monitor_file(Gio.FileMonitorFlags.NONE, None)
    monitor.connect("changed", lambda *_: GLib.timeout_add(400, check))
    GLib.idle_add(check)
    GLib.MainLoop().run()


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--capture":
        capture(Path(sys.argv[2]))
    elif not Path("/run/live/medium").exists():
        watch()
