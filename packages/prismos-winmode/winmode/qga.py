"""The QEMU guest agent in Windows (channel org.qemu.guest_agent.0).

It runs as SYSTEM in session 0: right for the clock, passwords, installs
and checks. Anything that needs the person's own session goes through
prismos-guest instead (guestlink.py).
"""

import base64
import time

from . import virsh


def ping(domain, timeout=3):
    try:
        virsh.agent_command(domain, {"execute": "guest-ping"}, timeout=timeout)
        return True
    except (virsh.VirshError, ValueError):
        return False


def wait(domain, seconds):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        if ping(domain, 2):
            return True
        time.sleep(0.25)
    return False


def set_time(domain):
    """A paused or restored guest's clock is behind by however long it was
    stopped (brief 5.6)."""
    virsh.agent_command(domain, {"execute": "guest-set-time", "arguments": {"time": time.time_ns()}}, timeout=10)


def set_password(domain, account, password):
    virsh.agent_command(domain, {"execute": "guest-set-user-password", "arguments": {
        "username": account, "password": base64.b64encode(password.encode()).decode(), "crypted": False}}, timeout=20)


class GuestTimeout(TimeoutError):
    """A program run in Windows outlasted its time and is still running
    there, as `pid`."""

    def __init__(self, text, pid):
        super().__init__(text)
        self.pid = pid


class ReadFailed(RuntimeError):
    """The agent couldn't read files at all (too old, or the command is
    turned off), as opposed to the file not being there."""


def run(domain, path, args, timeout=60):
    """Runs a program, waits for it, returns (exit code, stdout, stderr)."""
    r = virsh.agent_command(domain, {"execute": "guest-exec", "arguments": {
        "path": path, "arg": list(args), "capture-output": True}}, timeout=30)
    pid = r["return"]["pid"]
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        s = virsh.agent_command(domain, {"execute": "guest-exec-status", "arguments": {"pid": pid}}, timeout=10)["return"]
        if s.get("exited"):
            out = base64.b64decode(s.get("out-data", "")).decode("utf-8", "replace")
            err = base64.b64decode(s.get("err-data", "")).decode("utf-8", "replace")
            return s.get("exitcode", 1), out, err
        time.sleep(0.25)
    raise GuestTimeout(f"{path} still running after {timeout} s", pid)


def running(domain, pid):
    """Whether a program run() started is still running. True when the
    agent can't say, so a caller waits rather than starting another."""
    try:
        s = virsh.agent_command(domain, {"execute": "guest-exec-status", "arguments": {"pid": pid}}, timeout=10)["return"]
        return not s.get("exited")
    except (virsh.VirshError, ValueError, KeyError):
        return True


def kill(domain, pid):
    """Ends a program run() left running, and whatever it started. Best
    effort: True once it has gone."""
    try:
        run(domain, r"C:\Windows\System32\taskkill.exe", ["/F", "/T", "/PID", str(pid)], 20)
    except (virsh.VirshError, ValueError, KeyError, TimeoutError):
        pass
    return not running(domain, pid)


def powershell(domain, script, timeout=60):
    script = "$ProgressPreference = 'SilentlyContinue'; " + script
    enc = base64.b64encode(script.encode("utf-16-le")).decode()
    return run(domain, r"C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe",
               ["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-EncodedCommand", enc], timeout)


def read_file(domain, guest_path, most=64 * 1024):
    """A small file's bytes, read by the agent itself, or None when it
    isn't there. Starts no process in Windows: a PowerShell per read took
    over a minute to start in a slow (nested) virtual PC, and the reads
    that timed out kept running there and piled up (issue 402)."""
    try:
        h = virsh.agent_command(domain, {"execute": "guest-file-open",
                                         "arguments": {"path": guest_path, "mode": "rb"}})["return"]
    except virsh.VirshError as e:
        # The agent's own words for a file it couldn't open, whatever
        # Windows' language: missing, or held open for a moment.
        if "failed to open file" in str(e):
            return None
        raise ReadFailed(str(e)) from None
    except (ValueError, KeyError) as e:
        raise ReadFailed(str(e)) from None
    try:
        r = virsh.agent_command(domain, {"execute": "guest-file-read",
                                         "arguments": {"handle": h, "count": most}})["return"]
        return base64.b64decode(r.get("buf-b64", ""))
    except (virsh.VirshError, ValueError, KeyError, TypeError) as e:
        raise ReadFailed(str(e)) from None
    finally:
        try:
            virsh.agent_command(domain, {"execute": "guest-file-close", "arguments": {"handle": h}})
        except (virsh.VirshError, ValueError):
            pass


def write_file(domain, guest_path, data, chunk=48 * 1024):
    h = virsh.agent_command(domain, {"execute": "guest-file-open", "arguments": {"path": guest_path, "mode": "wb"}})["return"]
    try:
        for i in range(0, len(data), chunk):
            virsh.agent_command(domain, {"execute": "guest-file-write", "arguments": {
                "handle": h, "buf-b64": base64.b64encode(data[i:i + chunk]).decode()}}, timeout=30)
    finally:
        virsh.agent_command(domain, {"execute": "guest-file-close", "arguments": {"handle": h}})
