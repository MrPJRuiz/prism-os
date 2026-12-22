#!/usr/bin/python3
"""What each kind of network lets through, tried with real packets.

Loads the rules settings-firewall builds into a network namespace joined by
a cable to a second one playing the router and the other devices, and tries
each thing people use on a network. Nothing touches this computer's own
network or firewall, and no root is needed.

    python3 -I firewall_reach_test.py [--table] [path/to/settings-firewall]

Where a process may not make namespaces, as in a plain container, two
containers do instead: one runs it with --serve SOCKET, and the other with
REACH_INNER=1, REACH_FAR=SOCKET and the first one's process id as it sees
it in REACH_FAR_PID. Both need NET_ADMIN and no network of their own.
"""

import importlib.machinery
import importlib.util
import json
import os
import select
import socket
import struct
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
PC, ROUTER = "192.168.77.20", "192.168.77.1"
PC6, ROUTER6 = "fe80::20", "fe80::1"
UUID = "11111111-2222-3333-4444-555555555555"
STATES = ("public", "", "unanswered", "work", "work+", "home")
NAMES = {"public": "Public", "": "Not chosen", "unanswered": "Not answered", "work": "Work", "work+": "Work, sharing on", "home": "Home"}


def load(path):
    sys.path.insert(0, os.path.dirname(os.path.abspath(path)))
    loader = importlib.machinery.SourceFileLoader("settings_firewall", path)
    spec = importlib.util.spec_from_loader("settings_firewall", loader)
    module = importlib.util.module_from_spec(spec)
    sys.dont_write_bytecode = True
    loader.exec_module(module)
    return module


def rules(fw, state):
    """The rules for one state, as if every server were installed."""
    cfg = json.loads(json.dumps(fw.DEFAULT))
    cfg["services"] = dict.fromkeys(fw.SERVICES, True)
    if state:
        cfg["networks"][UUID] = state.rstrip("+")
    if state == "work+":
        cfg["work"] = dict.fromkeys(cfg.get("work", {}), True)
    net = {"uuid": UUID, "name": "Test", "type": "802-3-ethernet", "device": "lan", "shared": False,
           "v4": ["192.168.77.0/24"], "v6": ["fe80::/10"], "gateways": [ROUTER]}
    present = os.path.exists
    fw.os.path.exists = lambda p: True if str(p).startswith(("/usr/sbin/", "/usr/bin/", "/usr/libexec/")) else present(p)
    try:
        return fw.ruleset(cfg, "standard", [net], [], [])
    finally:
        fw.os.path.exists = present


def serve(control):
    """The other namespace's side: makes sockets there and hands them over,
    and runs commands there."""
    while True:
        data = control.recv(65536)
        if not data:
            return
        what, args = json.loads(data)
        if what == "socket":
            with socket.socket(*args) as s:
                socket.send_fds(control, [b"ok"], [s.fileno()])
        else:
            p = subprocess.run(args, capture_output=True, text=True)
            control.send(json.dumps([p.returncode, p.stdout, p.stderr]).encode())


class Far:
    """The other namespace: a child process with a network of its own, or
    whoever answers at REACH_FAR (see main)."""

    def __init__(self):
        path = os.environ.get("REACH_FAR")
        if path:
            self.control = socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET)
            self.control.connect(path)
            self.pid = int(os.environ["REACH_FAR_PID"])
            return
        self.control, theirs = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET)
        self.pid = os.fork()
        if self.pid == 0:
            self.control.close()
            os.unshare(os.CLONE_NEWNET)
            serve(theirs)
            os._exit(0)
        theirs.close()
        # Answers once it has left this namespace.
        self.run("true")

    def socket(self, *args):
        self.control.send(json.dumps(["socket", args]).encode())
        _, fds, _, _ = socket.recv_fds(self.control, 16, 1)
        return socket.socket(fileno=fds[0])

    def run(self, *args):
        self.control.send(json.dumps(["run", args]).encode())
        code, out, err = json.loads(self.control.recv(1 << 20))
        if code:
            raise subprocess.CalledProcessError(code, args, out, err)
        return subprocess.CompletedProcess(args, code, out, err)


def sh(*args):
    return subprocess.run(args, check=True, capture_output=True, text=True)


def kernel(run, *settings):
    """Only where they differ: a container has them set from outside, and
    can't write them."""
    for setting in settings:
        name, value = setting.split("=")
        if run("cat", "/proc/sys/" + name.replace(".", "/")).stdout.strip() != value:
            run("sysctl", "-qw", setting)


def got(sock, wait=0.4):
    return bool(select.select([sock], [], [], wait)[0])


def udp(maker, addr="", port=0, family=socket.AF_INET):
    s = maker(family, socket.SOCK_DGRAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
    if family == socket.AF_INET6:
        s.bind((addr, port, 0, socket.if_nametoindex("lan") if maker is socket.socket else far_index))
    else:
        s.bind((addr, port))
    return s


def tcp_in(far, port):
    """Another device connects to a server on this PC."""
    with socket.create_server((PC, port)):
        c = far.socket(socket.AF_INET, socket.SOCK_STREAM)
        with c:
            c.settimeout(0.4)
            try:
                c.connect((PC, port))
                return True
            except OSError:
                return False


def tcp_out(far, port):
    server = far.socket(socket.AF_INET, socket.SOCK_STREAM)
    with server:
        server.bind((ROUTER, port))
        server.listen()
        try:
            with socket.create_connection((ROUTER, port), 0.5):
                return True
        except OSError:
            return False


def udp_in(far, port, to=PC, group=None):
    with udp(socket.socket, "", port) as mine, udp(far.socket, ROUTER) as theirs:
        if group:
            mine.setsockopt(socket.IPPROTO_IP, socket.IP_ADD_MEMBERSHIP, socket.inet_aton(group) + socket.inet_aton(PC))
            theirs.setsockopt(socket.IPPROTO_IP, socket.IP_MULTICAST_IF, socket.inet_aton(ROUTER))
        theirs.sendto(b"hello", (group or to, port))
        return got(mine)


def reply_to_multicast(far, port, target):
    """A question sent to everyone, answered by one device from its own
    address: what connection tracking cannot pair up."""
    with udp(socket.socket, PC) as mine, udp(far.socket, ROUTER, port) as theirs:
        mine.setsockopt(socket.IPPROTO_IP, socket.IP_MULTICAST_IF, socket.inet_aton(PC))
        mine.sendto(b"who is there", (target, port))
        theirs.sendto(b"me", (PC, mine.getsockname()[1]))
        return got(mine)


def dns(far):
    with udp(socket.socket, PC) as mine, udp(far.socket, ROUTER, 53) as theirs:
        mine.sendto(b"q", (ROUTER, 53))
        if not got(theirs):
            return False
        _, who = theirs.recvfrom(100)
        theirs.sendto(b"a", who)
        return got(mine)


def dhcp(far):
    with udp(socket.socket, "", 68) as mine, udp(far.socket, ROUTER, 67) as theirs:
        theirs.sendto(b"offer", ("255.255.255.255", 68))
        return got(mine)


def dhcp6(far, port):
    with udp(socket.socket, PC6, 546, socket.AF_INET6) as mine, udp(far.socket, ROUTER6, port, socket.AF_INET6) as theirs:
        theirs.sendto(b"reply", (PC6, 546, 0, far_index))
        return got(mine)


def ping_out(family="-4", target=ROUTER):
    return subprocess.run(["ping", family, "-c1", "-W1", target], capture_output=True).returncode == 0


def ping_in(far):
    try:
        far.run("ping", "-c1", "-W1", PC)
        return True
    except subprocess.CalledProcessError:
        return False


def neighbour(far):
    """The router asks which device has this PC's IPv6 address, with an
    empty table on both sides."""
    far.run("ip", "-6", "neigh", "flush", "dev", "lan")
    try:
        far.run("ping", "-6", "-c1", "-W1", "-I", "lan", PC6)
    except subprocess.CalledProcessError:
        pass
    out = far.run("ip", "-6", "neigh", "show", PC6, "dev", "lan").stdout
    return "lladdr" in out


def checksum(data):
    if len(data) % 2:
        data += b"\0"
    total = sum(struct.unpack("!%dH" % (len(data) // 2), data))
    total = (total >> 16) + (total & 0xffff)
    return ~(total + (total >> 16)) & 0xffff


def router_advert(far):
    """An address from the router's announcement."""
    s = far.socket(socket.AF_INET6, socket.SOCK_RAW, socket.IPPROTO_ICMPV6)
    with s:
        s.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_MULTICAST_HOPS, 255)
        s.bind((ROUTER6, 0, 0, far_index))
        prefix = struct.pack("!BBBBIII16s", 3, 4, 64, 0xc0, 3600, 3600, 0, socket.inet_pton(socket.AF_INET6, "fd77::"))
        s.sendto(struct.pack("!BBHBBHII", 134, 0, 0, 64, 0, 1800, 0, 0) + prefix, ("ff02::1", 0, 0, far_index))
    time.sleep(0.3)
    found = "fd77::" in sh("ip", "-6", "addr", "show", "dev", "lan").stdout
    subprocess.run("ip -6 addr flush dev lan scope global; ip -6 route flush dev lan proto ra", shell=True, capture_output=True)
    return found


def igmp(far):
    """The router asks who is still listening to a group. A PC that stays
    silent is dropped from the group by the router or switch, and with it
    everything found over multicast."""
    group = "239.255.255.250"
    raw = far.socket(socket.AF_INET, socket.SOCK_RAW, socket.IPPROTO_IGMP)
    # What crosses the cable, whatever the router's own memberships are.
    wire = far.socket(socket.AF_PACKET, socket.SOCK_DGRAM, socket.htons(0x0800))
    wire.bind(("lan", 0x0800))

    def heard(wait):
        end = time.time() + wait
        while time.time() < end:
            if got(wire, 0.1):
                packet, where = wire.recvfrom(200)
                if packet[9] == socket.IPPROTO_IGMP and where[2] != socket.PACKET_OUTGOING:
                    return True
        return False

    with udp(socket.socket, "", 41900) as mine, raw, wire:
        mine.setsockopt(socket.IPPROTO_IP, socket.IP_ADD_MEMBERSHIP, socket.inet_aton(group) + socket.inet_aton(PC))
        # The PC announces a new membership twice by itself.
        end = time.time() + 2.5
        while time.time() < end:
            heard(0.2)
        raw.setsockopt(socket.IPPROTO_IP, socket.IP_MULTICAST_IF, socket.inet_aton(ROUTER))
        raw.setsockopt(socket.IPPROTO_IP, socket.IP_MULTICAST_LOOP, 0)
        body = struct.pack("!BBH4s", 0x11, 2, 0, socket.inet_aton(group))
        raw.sendto(body[:2] + struct.pack("!H", checksum(body)) + body[4:], (group, 0))
        return heard(1.5)


# Each check, and the states it must pass in.
ALWAYS = set(STATES)
TRUSTED = {"work", "work+", "home"}
OWN = {"work+", "home"}
CHECKS = [
    ("Open the router's page (80, 443)", lambda f: tcp_out(f, 80) and tcp_out(f, 443), ALWAYS),
    ("Reach a NAS, printer or PC by address (445, 631, 3389)", lambda f: all(tcp_out(f, p) for p in (445, 631, 3389)), ALWAYS),
    ("Name lookups from the router", dns, ALWAYS),
    ("An address from the router (DHCP)", dhcp, ALWAYS),
    ("DHCPv6 answer from port 547", lambda f: dhcp6(f, 547), ALWAYS),
    ("DHCPv6 answer from any other port", lambda f: dhcp6(f, 40547), ALWAYS),
    ("IPv6 router announcements", router_advert, ALWAYS),
    ("IPv6 neighbour discovery", neighbour, ALWAYS),
    ("The router's multicast membership check (IGMP)", igmp, ALWAYS),
    ("Ping the router", lambda f: ping_out(), ALWAYS),
    ("Being pinged (IPv4)", ping_in, set()),
    ("Find printers, Chromecast, AirPlay (mDNS)", lambda f: udp_in(f, 5353, group="224.0.0.251"), TRUSTED | {""}),
    ("Find Windows PCs and NAS (WS-Discovery, NetBIOS)",
     lambda f: reply_to_multicast(f, 3702, "239.255.255.250") and reply_to_multicast(f, 137, "192.168.77.255"), TRUSTED | {""}),
    ("Find routers, TVs, media servers (SSDP, UPnP)", lambda f: reply_to_multicast(f, 1900, "239.255.255.250"), TRUSTED),
    ("Linked devices reach this PC (1716 to 1718)", lambda f: tcp_in(f, 1716) and tcp_in(f, 1717) and udp_in(f, 1718), OWN),
    ("Mirrored folders (1719)", lambda f: tcp_in(f, 1719), {"home"}),
    ("This PC's shared folders (445)", lambda f: tcp_in(f, 445), OWN),
    ("Remote Desktop to this PC (3389)", lambda f: tcp_in(f, 3389), OWN),
    ("SSH to this PC (22)", lambda f: tcp_in(f, 22), OWN),
]


def main():
    args = [a for a in sys.argv[1:] if a != "--table"]
    if args[:1] == ["--serve"]:
        with socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET) as s:
            s.bind(args[1])
            s.listen(1)
            serve(s.accept()[0])
        return
    path = os.path.abspath(args[0] if args else os.path.join(HERE, "..", "data", "settings-firewall"))
    if os.environ.get("REACH_INNER") != "1":
        os.environ["REACH_INNER"] = "1"
        os.execvp("unshare", ["unshare", "-Urn", sys.executable, "-I", os.path.abspath(__file__)] + sys.argv[1:-1 if args else None] + ([path] if args else []))
    global far_index
    fw = load(path)
    # Never let a real PC's stored SSH restrictions change the test matrix.
    fw.prism_ssh.read = lambda: None
    sh("ip", "link", "set", "lo", "up")
    far = Far()
    sh("ip", "link", "add", "lan", "type", "veth", "peer", "name", "lan2")
    sh("ip", "link", "set", "lan2", "netns", str(far.pid))
    far.run("ip", "link", "set", "lan2", "name", "lan")
    for run, v4, v6 in ((sh, PC, PC6), (far.run, ROUTER, ROUTER6)):
        kernel(run, "net.ipv6.conf.lan.accept_dad=0", "net.ipv6.conf.lan.addr_gen_mode=1", "net.ipv4.igmp_max_memberships=40",
               # Or the second announcement of a membership comes up to ten
               # seconds later, and passes for an answer.
               "net.ipv4.conf.lan.igmpv2_unsolicited_report_interval=100")
        run("ip", "addr", "add", v4 + "/24", "brd", "+", "dev", "lan")
        run("ip", "link", "set", "lan", "up")
        run("ip", "-6", "addr", "add", v6 + "/64", "dev", "lan", "nodad")
        run("ip", "route", "add", "default", "dev", "lan")
    far.run("ip", "link", "set", "lo", "up")
    far_index = int(json.loads(far.run("ip", "-j", "link", "show", "lan").stdout)[0]["ifindex"])
    kernel(sh, "net.ipv6.conf.lan.accept_ra=2", "net.ipv6.conf.lan.autoconf=1")
    # Prism OS (Kicksecure) ignores pings whatever the firewall says; off here
    # so the firewall's own answer shows.
    kernel(sh, "net.ipv4.icmp_echo_ignore_all=0")
    time.sleep(1)

    def table(state):
        p = subprocess.run(["nft", "-f", "-"], input=rules(fw, state), text=True, capture_output=True)
        if p.returncode:
            sys.exit("rules for %r did not load: %s" % (state, p.stderr))

    # Every check has to work with no firewall at all, or it proves nothing.
    results = {}
    subprocess.run(["nft", "delete", "table", "inet", fw.TABLE], capture_output=True)
    bad = [name for name, check, _ in CHECKS if not check(far)]
    if bad:
        print("broken without any firewall:", ", ".join(bad))
        far.control.close()
        sys.exit(2)
    failed = 0
    for state in STATES:
        table(state)
        for name, check, passes in CHECKS:
            ok = check(far)
            results[name, state] = ok
            if ok != (state in passes):
                failed += 1
                if "--table" not in sys.argv:
                    print("FAIL %s on %s: %s" % (name, NAMES[state], "got through" if ok else "was blocked"))
    # Managed SSH deliberately stays Home-only, even on Work with sharing.
    fw.prism_ssh.read = lambda: {"port": 2222, "boot": True, "address": ""}
    for state in STATES:
        table(state)
        ok = tcp_in(far, 2222)
        results["Managed SSH", state] = ok
        if ok != (state == "home"):
            failed += 1
            print("FAIL managed SSH on", NAMES[state])
    far.control.close()
    if "--table" in sys.argv:
        print("%-56s" % "" + " | ".join("%-12s" % NAMES[s][:12] for s in STATES))
        for name, _, _ in CHECKS:
            print("%-56s" % name + " | ".join("%-12s" % ("yes" if results[name, s] else "-") for s in STATES))
        print("%-56s" % "Managed SSH" + " | ".join("%-12s" % ("yes" if results["Managed SSH", s] else "-") for s in STATES))
        sys.exit(1 if failed else 0)
    print("%d checks, %d failed" % (len(results), failed))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
