#!/usr/bin/python3 -I
"""Read-only hardware check for a Prism boot with Secure Boot expected on."""
import json
import os
from pathlib import Path
import re
import subprocess


def read(path):
    try:
        return path.read_bytes()
    except FileNotFoundError:
        return None


def main():
    if os.geteuid():
        raise SystemExit("Run as root on the installed system.")
    efi = Path("/sys/firmware/efi")
    table = efi / "mok-variables"
    runtime = efi / "efivars"
    if not runtime.is_dir():
        raise SystemExit("UEFI runtime variables unavailable.")
    checks = {"kernel": os.uname().release}
    for name in ("SecureBoot", "SetupMode", "MokSBStateRT", "MokListTrustedRT"):
        guid = ("605dab50-e046-4300-abb6-3dd810dd8b23" if name.startswith("Mok")
                else "8be4df61-93ca-11d2-aa0d-00e098032b8c")
        for source, value in (("shim", read(table / name)),
                              ("runtime", read(runtime / f"{name}-{guid}"))):
            if value is not None and source == "runtime":
                value = value[4:]
            checks[source + "_" + name] = value[0] if value in (b"\x00", b"\x01") else None
    for name in ("MokListRT", "MokListXRT"):
        value = read(table / name)
        checks[name + "_bytes"] = len(value) if value is not None else None
    log = subprocess.check_output(["journalctl", "-k", "-b", "-o", "cat", "--no-pager"],
                                  text=True, errors="replace")
    checks["kernel_secureboot"] = re.findall(r"^secureboot: Secure boot (\w+)", log, re.M)
    checks["lockdown"] = (read(Path("/sys/kernel/security/lockdown")) or b"").decode().strip()
    report = json.loads(subprocess.check_output(["/usr/libexec/prismos/anticheat-check"]))
    checks["settings"] = report["secure_boot"]
    checks["signing"] = report["signing"]["state"]
    checks["untrusted"] = report["untrusted"]
    checks["nvidia_taint"] = {p.parent.name: p.read_text().strip()
                              for p in Path("/sys/module").glob("nvidia*/taint")}
    print(json.dumps(checks, indent=2))
    return (checks["kernel_secureboot"] == ["enabled"] and checks["settings"] == "on"
            and checks["runtime_SecureBoot"] != 0 and checks["shim_SecureBoot"] == 1
            and checks["shim_SetupMode"] == 0 and checks["runtime_SetupMode"] != 1
            and checks["runtime_MokSBStateRT"] != 1 and checks["shim_MokSBStateRT"] != 1
            and re.search(r"\[(integrity|confidentiality)\]", checks["lockdown"])
            and not checks["untrusted"]
            and (not report["nvidia"] or "nvidia" in checks["nvidia_taint"])
            and all("E" not in flags for flags in checks["nvidia_taint"].values()))


if __name__ == "__main__":
    raise SystemExit(0 if main() else 1)
