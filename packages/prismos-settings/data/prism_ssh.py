"""Prism SSH policy. Called by the serialized, polkit-authorized firewall helper."""
import ipaddress
import json
import os
from pathlib import Path
import pwd
import re
import subprocess
import tempfile

STATE = Path("/etc/prismos/ssh.json")
CONF = Path("/etc/ssh/prism.conf")
KEYS = Path("/etc/ssh/prism-keys")
OVERRIDE = Path("/etc/systemd/system/ssh.service.d/50-prism.conf")
SESSION = Path("/run/prismos/ssh-session")
POOL = Path("/usr/share/prism-ssh")
UNIT = """[Unit]
After=prismos-network.service
[Service]
ExecStartPre=
ExecStartPre=/usr/libexec/prismos/settings-firewall ssh-check
ExecStartPre=/usr/sbin/sshd -t -f /etc/ssh/prism.conf
ExecStart=
ExecStart=/usr/sbin/sshd -D -f /etc/ssh/prism.conf
ExecReload=
ExecReload=/usr/sbin/sshd -t -f /etc/ssh/prism.conf
ExecReload=/bin/kill -HUP $MAINPID
"""


def read():
    return json.loads(STATE.read_text()) if STATE.exists() else {}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def normalize(data):
    require(isinstance(data, dict), "Invalid SSH settings.")
    out = {}
    for name, low, high in (("port", 1, 65535), ("tries", 1, 10), ("idle", 0, 1440)):
        value = data.get(name)
        require(type(value) is int and low <= value <= high, f"Set {name} between {low} and {high}.")
        out[name] = value
    for name in ("password", "sftp", "boot", "forward"):
        require(type(data.get(name)) is bool, "Invalid switch.")
        out[name] = data[name]
    address = data.get("address", "")
    if address:
        require(isinstance(address, str) and "%" not in address, "Use a single IP address.")
        ip = ipaddress.ip_address(address)
        require(not (ip.is_unspecified or ip.is_multicast or ip.is_loopback), "Enter a device address.")
        address = str(ip)
    out["address"] = address or ""
    require(isinstance(data.get("users"), list) and 1 <= len(data["users"]) <= 32,
            "Choose at least one local user.")
    users = {}
    for user in data["users"]:
        name = user["name"]
        require(re.fullmatch(r"[a-zA-Z_][a-zA-Z0-9_.-]{0,31}", name) and name not in users,
                "Enter a unique local username.")
        try:
            account = pwd.getpwnam(name)
        except KeyError:
            raise ValueError(f"No local account named {name}.")
        require(1000 <= account.pw_uid < 60000 and not account.pw_shell.endswith(("/false", "/nologin")),
                "Only regular login accounts can use SSH.")
        only = user.get("only") is True
        require(not only or out["sftp"], "Enable SFTP or remove the file-only account.")
        keys = {}
        for item in user["keys"]:
            label = item["label"].strip()
            require(label and label.isprintable() and len(label) <= 60, "Give the computer a short name.")
            parts = item["key"].strip().split()
            require(len(parts) >= 2 and parts[0] in ("ssh-ed25519", "sk-ssh-ed25519@openssh.com")
                    and len(parts[1]) < 2048, "Paste one Ed25519 public key, never a private key.")
            key = " ".join(parts[:2])
            fingerprint = subprocess.run(["ssh-keygen", "-l", "-f", "-"], input=key + "\n",
                                         text=True, capture_output=True, timeout=5)
            require(fingerprint.returncode == 0, "That public key is invalid.")
            fp = fingerprint.stdout.split()[1]
            require(fp not in keys, "This key is already authorized.")
            keys[fp] = dict(key=key, label=label, fingerprint=fp)
        require(out["password"] or keys, f"Add a public key for {name} or allow password sign-in.")
        users[name] = dict(name=name, only=only, keys=list(keys.values()))
    out["users"] = list(users.values())
    return out


def render(opts):
    yes = lambda flag: "yes" if flag else "no"
    suffix = "@" + opts["address"] if opts["address"] else ""
    lines = [
        f"Port {opts['port']}", "PermitRootLogin no", "PermitEmptyPasswords no",
        "PasswordAuthentication " + yes(opts["password"]), "KbdInteractiveAuthentication no",
        "PubkeyAuthentication yes", f"AuthorizedKeysFile {KEYS}/%u",
        "AllowUsers " + " ".join(u["name"] + suffix for u in opts["users"]),
        f"MaxAuthTries {opts['tries']}", "AllowTcpForwarding " + yes(opts["forward"]),
        "AllowStreamLocalForwarding no", "AllowAgentForwarding no", "X11Forwarding no",
        "Include /etc/ssh/sshd_config.d/30_security-misc.conf",
    ]
    if opts["idle"]:
        lines.append(f"ChannelTimeout session={opts['idle']}m")
    if opts["sftp"]:
        lines.append("Subsystem sftp internal-sftp")
    only = [u["name"] for u in opts["users"] if u["only"]]
    if only:
        lines.extend(["Match User " + ",".join(only), "ForceCommand internal-sftp",
                      "DisableForwarding yes", "PermitTTY no", "PermitUserRC no"])
    return "\n".join(lines) + "\n"


def atomic(path, data):
    if data is None:
        path.unlink(missing_ok=True)
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
        f.write(data)
        os.fchmod(f.fileno(), 0o644)
    os.replace(f.name, path)


def ctl(*args):
    return subprocess.run(["systemctl", *args], capture_output=True, text=True).returncode == 0


def install_server():
    # Refresh Debian even when sshd is already installed. Keep unrelated
    # repositories and their lists untouched. A disconnected PC can still
    # use cached packages or the ISO's matched OpenSSH set.
    env = dict(os.environ, DEBIAN_FRONTEND="noninteractive")
    apt = ["apt-get", "-o", "Acquire::Retries=0", "-o", "Acquire::https::Timeout=5",
           "-o", "Acquire::http::Timeout=5"]
    print("step Checking for OpenSSH updates", flush=True)
    sources = "/etc/apt/sources.list.d/debian.sources"
    refresh = ["-o", "Dir::Etc::sourcelist=" + sources, "-o", "Dir::Etc::sourceparts=-",
               "-o", "APT::Get::List-Cleanup=false"] if Path(sources).is_file() else []
    subprocess.run(apt + refresh + ["update", "-q"], capture_output=True, env=env)
    # Offer the bundled debs as candidates, without forcing a particular
    # version. APT chooses the newest eligible set across all sources.
    for package in sorted(POOL.glob("*.deb")):
        apt.extend(["--with-source", str(package)])
    install = ["--no-install-recommends", "--no-remove", "-y", "install", "openssh-server"]
    # Download before making changes. Never retry a failed dpkg transaction
    # with older packages or force a downgrade on a newer system.
    if subprocess.run(apt + ["--download-only"] + install, capture_output=True, env=env).returncode:
        # A stale online index may advertise an unreachable newer version.
        apt.extend(["-o", "Dir::Etc::sourcelist=-", "-o", "Dir::Etc::sourceparts=-"])
        print("step Using offline OpenSSH packages", flush=True)
    print("step Installing", flush=True)
    subprocess.run(apt + install, env=env, check=True)


def install():
    marker = Path("/etc/ssh/sshd_not_to_be_run")
    require(not marker.exists(), "SSH has been disabled by the system administrator.")
    if Path("/usr/sbin/sshd").exists() and ctl("is-active", "--quiet", "ssh.service"):
        return install_server()
    # Prevent package scripts from briefly starting an unconfigured listener.
    marker.touch(exist_ok=False)
    try:
        install_server()
    finally:
        if Path("/usr/sbin/sshd").exists():
            ctl("disable", "--now", "ssh.service")
        marker.unlink(missing_ok=True)


def configure(fw, data, on):
    old = fw.load_config()
    opts = normalize(data)
    if on:
        require(old["enabled"], "Turn on the firewall first.")
        install()
    require(not ctl("is-active", "--quiet", "ssh.socket"), "Disable SSH socket activation first.")
    before = read()
    running = ctl("is-active", "--quiet", "ssh.service")
    enabled = ctl("is-enabled", "--quiet", "ssh.service")
    files = {STATE: json.dumps(opts, indent=2).encode(), CONF: render(opts).encode(),
             OVERRIDE: UNIT.encode(), SESSION: b"on" if on and not opts["boot"] else None}
    for user in before.get("users", []):
        files[KEYS / user["name"]] = None
    for user in opts["users"]:
        files[KEYS / user["name"]] = "".join(k["key"] + "\n" for k in user["keys"]).encode()
    backup = {p: p.read_bytes() if p.exists() else None for p in files}
    try:
        if running:
            require(ctl("stop", "ssh.service"), "Could not stop SSH.")
        for path, content in files.items():
            atomic(path, content)
        require(ctl("daemon-reload"), "Could not reload SSH settings.")
        if on:
            Path("/run/sshd").mkdir(mode=0o755, exist_ok=True)
            subprocess.run(["/usr/sbin/sshd", "-t", "-f", str(CONF)], check=True)
        cfg = fw.load_config()
        cfg["services"]["ssh"] = on
        fw.write_json(fw.CONFIG, cfg)
        require(fw.apply(), "Could not update the firewall.")
        if Path("/usr/sbin/sshd").exists():
            require(ctl("enable" if on and opts["boot"] else "disable", "ssh.service"),
                    "Could not update SSH startup.")
        if on:
            require(ctl("start", "ssh.service"), "SSH failed to start. Check the port and service logs.")
    except BaseException:
        ctl("stop", "ssh.service")
        for path, content in backup.items():
            atomic(path, content)
        fw.write_json(fw.CONFIG, old)
        fw.apply()
        ctl("daemon-reload")
        ctl("enable" if enabled else "disable", "ssh.service")
        if running:
            ctl("start", "ssh.service")
        raise
