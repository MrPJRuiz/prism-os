"""Prism Settings hardware helpers. Run unprivileged as the logged-in user."""

import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time


def read(path):
    try:
        return path.read_text().strip()
    except OSError:
        return ""


def command(*args, timeout=5):
    return subprocess.run(args, capture_output=True, text=True, timeout=timeout,
                          env={**os.environ, "LC_ALL": "C", "NO_COLOR": "1"})


def query(*args):
    try:
        result = command(*args)
        return result.stdout.strip() if result.returncode == 0 else ""
    except (OSError, subprocess.TimeoutExpired):
        return ""


def row(title, description, **options):
    return dict(title=title, description=description, **options)


def network():
    rows = []
    for dev in sorted(Path("/sys/class/net").glob("*")):
        if not (dev / "device").exists():
            continue
        wifi = (dev / "wireless").exists() or (dev / "phy80211").exists()
        if read(dev / "type") != "1":
            continue
        speed = read(dev / "speed")
        state = read(dev / "operstate")
        driver = (dev / "device/driver").resolve().name
        detail = f"{state} · {driver}"
        if not wifi and speed.isdigit() and int(speed) > 0:
            detail += f" · {speed} Mbps · {read(dev / 'duplex')} duplex"
            if int(speed) <= 100:
                detail += " · For faster service, check the cable and switch port."
        uuid = query("nmcli", "-g", "GENERAL.CON-UUID", "device", "show", dev.name)
        rows.append(row(("Wi-Fi" if wifi else "Ethernet") + " · " + dev.name, detail))
        if not re.fullmatch(r"[0-9a-f-]{36}", uuid):
            continue
        if wifi:
            key = "802-11-wireless.powersave"
            choices = {"default": "Default", "ignore": "Unmanaged", "disable": "Off", "enable": "On"}
            title = "Wi-Fi power saving"
        elif (dev / "device/power/wakeup").exists():
            key = "802-3-ethernet.wake-on-lan"
            choices = {"default": "Default", "none": "Off", "magic": "Magic packet"}
            title = "Wake on LAN"
        else:
            continue
        current = query("nmcli", "-g", key, "connection", "show", "uuid", uuid)
        if not current:
            continue
        if wifi and current[0].isdigit():
            current = dict(enumerate(choices)).get(int(current[0]), current)
        if current not in choices:
            rows.append(row(title, f"Custom policy · {current}. Edit it in connection settings."))
            continue
        description = "Saved connection · applies on reconnect."
        if not wifi:
            description += " Wake also requires adapter and firmware support."
        rows.append(row(title, description, key=key, target=uuid, current=current, choices=choices))
    return dict(rows=rows, download=bool(shutil.which("curl")))


def drive_health():
    import dbus
    bus = dbus.SystemBus()
    service = "org.freedesktop.UDisks2"
    root = bus.get_object(service, "/org/freedesktop/UDisks2")
    objects = dbus.Interface(root, "org.freedesktop.DBus.ObjectManager").GetManagedObjects(timeout=4)
    rows = []
    for path, interfaces in objects.items():
        drive = interfaces.get(service + ".Drive")
        if not drive or drive.get("Optical") or not drive.get("Size"):
            continue
        title = str(drive.get("Model") or drive.get("Vendor") or "Drive")
        title += f" · {drive['Size'] / 1e9:.0f} GB"
        nvme = service + ".NVMe.Controller"
        smart = interfaces.get(nvme) or interfaces.get(service + ".Drive.Ata", {})
        if not smart.get("SmartUpdated"):
            rows.append(row(title, "No SMART report available"))
            continue
        warnings = list(smart.get("SmartCriticalWarning", []))
        if smart.get("SmartFailing"):
            warnings.append("SMART failure")
        details = [", ".join(warnings) if warnings else "No SMART warning reported"]
        if smart.get("SmartTemperature"):
            details.append(f"{smart['SmartTemperature'] - 273.15:.0f} °C")
        if nvme in interfaces:
            try:
                attrs = dbus.Interface(bus.get_object(service, path), nvme).SmartGetAttributes(
                    {"auth.no_user_interaction": dbus.Boolean(True)}, timeout=2)
                if "percent_used" in attrs:
                    details.append(f"{int(attrs['percent_used'])}% estimated life used")
                if attrs.get("media_errors"):
                    details.append(f"{attrs['media_errors']} media errors")
            except dbus.DBusException:
                pass
        if "SmartPowerOnHours" in smart:
            details.append(f"{smart['SmartPowerOnHours']} hours")
        elif smart.get("SmartPowerOnSeconds"):
            details.append(f"{smart['SmartPowerOnSeconds'] // 3600} hours")
        details.append(time.strftime("Report %Y-%m-%d %H:%M", time.localtime(smart["SmartUpdated"])))
        rows.append(row(title, " · ".join(details)))
    return rows


def storage():
    try:
        rows = drive_health()
    except (ImportError, OSError, RuntimeError):
        rows = []
    except Exception as error:
        if not type(error).__module__.startswith("dbus"):
            raise
        rows = []
    if not rows:
        rows.append(row("Drive health unavailable", "No drive reports were returned by the system disk service."))
    discard = any(int(read(p) or 0) > 0 for p in Path("/sys/block").glob("*/queue/discard_max_bytes")
                  if (p.parents[1] / "device").exists())
    trim = discard and query("systemctl", "show", "-p", "LoadState", "--value", "fstrim.service") == "loaded"
    if trim:
        timer = query("systemctl", "show", "-p", "ActiveState", "--value", "fstrim.timer")
        rows.append(row("Scheduled TRIM", timer or "Unknown"))
    return dict(rows=rows, trim=trim, firmware=bool(shutil.which("fwupdmgr")))


def power():
    rows = []
    for sensor in sorted(Path("/sys/class/hwmon").glob("hwmon*")):
        name = read(sensor / "name")
        name = read(sensor / "device/model") or {"coretemp": "Intel CPU", "k10temp": "AMD CPU",
                                               "amdgpu": "AMD GPU", "acpitz": "ACPI thermal zone"}.get(name, name)
        temperatures = []
        fans = []
        for p in sensor.glob("temp*_input"):
            raw = read(p)
            if raw.lstrip("-").isdigit() and -30000 < int(raw) < 150000:
                temperatures.append((int(raw), read(p.with_name(p.name.replace("_input", "_label")))))
        for p in sensor.glob("fan*_input"):
            speed = read(p)
            if speed.isdigit():
                fans.append(p.name.split("_")[0] + " " + speed + " RPM")
        if temperatures:
            peak, label = max(temperatures)
            fans.insert(0, f"{label or 'Warmest sensor'} · {peak / 1000:.1f} °C")
        if fans:
            rows.append(row(name, " · ".join(fans)))
    nvidia = Path("/proc/driver/nvidia/gpus")
    if nvidia.is_dir():
        for line in query("nvidia-smi", "--query-gpu=name,temperature.gpu,fan.speed,power.draw",
                          "--format=csv,noheader,nounits").splitlines():
            fields = line.split(", ")
            if len(fields) == 4:
                values = [v + unit for v, unit in zip(fields[1:], (" °C", "% fan", " W"))
                          if re.fullmatch(r"\d+(\.\d+)?", v)]
                if values:
                    rows.append(row(fields[0], " · ".join(values)))
    limit = False
    for supply in Path("/sys/class/power_supply").glob("*"):
        end = read(supply / "charge_control_end_threshold")
        if end.isdigit() and read(supply / "type") == "Battery":
            limit = True
            rows.append(row(supply.name + " charge limit", end + "%"))
    return dict(rows=rows, charge=limit, monitor=bool(shutil.which("plasma-systemmonitor")),
                nvidia=bool(shutil.which("nvidia-settings") and nvidia.is_dir()))


def gaming():
    rows = []
    cache = Path(os.getenv("XDG_CACHE_HOME") or Path.home() / ".cache")
    for folder in ("nvidia/GLCache", "nvidia/ComputeCache", "mesa_shader_cache", "mesa_shader_cache_db"):
        if cache.is_absolute() and (cache / folder).is_dir() and not (cache / folder).is_symlink():
            size = query("du", "-sh", "--", str(cache / folder))
            if size:
                rows.append(row(folder, size.split()[0] + " cached · keep for faster shader reuse",
                                folder=(cache / folder).as_uri()))
    return dict(rows=rows, nvidia=Path("/proc/driver/nvidia/gpus").is_dir(),
                booster=next((p for p in ("/usr/bin/gamemoderun", "/usr/games/gamemoderun")
                              if os.access(p, os.X_OK)), ""),
                mango=any(Path("/usr/share/vulkan/implicit_layer.d").glob("*[Mm]ango*json")),
                monitor=bool(shutil.which("plasma-systemmonitor")))


def write_test(folder):
    if not os.path.isabs(folder) or shutil.disk_usage(folder).free < 512 * 1024 ** 2:
        raise ValueError("Choose a local folder with at least 512 MiB free.")
    with tempfile.TemporaryFile(dir=folder) as out:
        block = os.urandom(1024 ** 2)
        start = time.monotonic()
        for _ in range(128):
            out.write(block)
        out.flush()
        os.fsync(out.fileno())
        return f"128 MiB write including flush · {128 / (time.monotonic() - start):.1f} MiB/s"


def perform(info, area, action, target, value):
    if area == "network" and action == "download" and info["download"]:
        result = command("curl", "-q", "-fsS", "--max-time", "35", "-o", "/dev/null",
                         "-w", "%{size_download} %{speed_download}",
                         "https://speed.cloudflare.com/__down?bytes=25000000", timeout=40)
        if not result.returncode and result.stdout.startswith("25000000 "):
            return f"Cloudflare download · {float(result.stdout.split()[1]) * 8 / 1e6:.1f} Mbps including connection time"
        raise ValueError("Download test failed. Check your connection or try again later.")
    if area == "network":
        for item in info["rows"]:
            if item.get("key") == action and item.get("target") == target and value in item["choices"]:
                result = command("nmcli", "connection", "modify", "uuid", target, action, value, timeout=30)
                if result.returncode:
                    raise ValueError("NetworkManager could not save this preference.")
                return "Saved. Reconnect for the change to take effect."
    if area == "storage":
        if action == "write":
            return write_test(target)
        if action == "trim" and info["trim"]:
            result = command("systemctl", "start", "--no-block", "fstrim.service", timeout=45)
            if result.returncode:
                raise ValueError("TRIM could not start. Check administrator access.")
            return "TRIM was queued for eligible mounted filesystems."
        if action == "firmware" and info["firmware"]:
            result = command("fwupdmgr", "get-updates", "--json", "--no-metadata-check", timeout=40)
            if result.returncode not in (0, 2):
                raise ValueError("Firmware service unavailable. Check for updates in Settings.")
            devices = json.loads(result.stdout).get("Devices", [])
            updates = [d["Name"] for d in devices if d.get("Releases")]
            return "Firmware updates available for " + ", ".join(updates) if updates else "No updates reported by the local firmware catalog."
    raise ValueError("This option is no longer available. Refresh and try again.")


def main(area, action="", target="", value=""):
    probe = {"network": network, "storage": storage, "power": power, "gaming": gaming}[area]
    info = probe()
    if action:
        try:
            message = perform(info, area, action, target, value)
            if area == "network" and action != "download":
                info = probe()
        except subprocess.TimeoutExpired:
            message = "The operation timed out. Refresh to check its status."
        except OSError as error:
            message = error.strerror
        except ValueError as error:
            message = str(error)
        info["message"] = message
    return info


if __name__ == "__main__":
    print(json.dumps(main(*sys.argv[1:])))
