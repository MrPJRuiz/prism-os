"""Manage Steam launch options for an explicitly selected account and game."""

import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
from dataclasses import dataclass


@dataclass
class Field:
    value: object
    start: int
    end: int
    key_start: int = 0


# Keep source offsets. Re-serializing localconfig would change unrelated
# settings, duplicate keys, escapes and comments owned by other Steam features.
TOKEN = re.compile(r'\s+|//[^\n]*|[{}]|"(?:[^"\\]|\\.)*"')


def parse(text):
    stack = [Field({}, 0, len(text))]
    key = None
    pos = 0
    while pos < len(text):
        match = TOKEN.match(text, pos)
        if not match:
            raise ValueError("Unsupported Steam file format.")
        pos = match.end()
        token = match.group()
        if token.isspace() or token.startswith("//"):
            continue
        if token == "}":
            if len(stack) == 1 or key is not None:
                raise ValueError("Incomplete Steam settings.")
            stack.pop().end = pos
            continue
        if token == "{":
            if key is None or len(stack) > 100:
                raise ValueError("Invalid Steam section.")
            field = Field({}, match.start(), pos)
        else:
            value = re.sub(r'\\(["\\])', r'\1', token[1:-1])
            if key is None:
                key = value.lower()
                start = match.start()
                continue
            field = Field(value, match.start(), pos)
        field.key_start = start
        stack[-1].value.setdefault(key, []).append(field)
        key = None
        if token == "{":
            stack.append(field)
    if len(stack) != 1 or key is not None:
        raise ValueError("Incomplete Steam settings.")
    return stack[0]


def get(node, key):
    if not isinstance(node.value, dict):
        raise ValueError("Invalid Steam section.")
    matches = node.value.get(key.lower(), [])
    if len(matches) > 1:
        raise ValueError("Duplicate Steam settings. No changes made.")
    return matches[0] if matches else None


def scalar(node, key):
    field = get(node, key)
    if field and not isinstance(field.value, str):
        raise ValueError("Expected a Steam setting.")
    return field.value if field else None


def quote(value):
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'


def location(text, app):
    node = get(parse(text), "UserLocalConfigStore")
    if not node or not isinstance(node.value, dict):
        raise ValueError("Unrecognized Steam account file.")
    path = ["Software", "Valve", "Steam", "apps", app]
    while path:
        child = get(node, path[0])
        if not child:
            break
        node = child
        path.pop(0)
    if not isinstance(node.value, dict):
        raise ValueError("Invalid Steam game section.")
    field = None if path else get(node, "LaunchOptions")
    if field and not isinstance(field.value, str):
        raise ValueError("Invalid Steam launch options.")
    return node, path, field


def edit(text, app, value):
    node, missing, field = location(text, app)
    if field:
        if value is None:
            return text[:field.key_start] + text[field.end:]
        return text[:field.start] + quote(value) + text[field.end:]
    line = '"LaunchOptions"\t\t' + quote(value)
    for key in reversed(missing):
        line = quote(key) + "\n{\n" + line + "\n}"
    newline = "\r\n" if "\r\n" in text else "\n"
    return text[:node.end-1] + newline + line.replace("\n", newline) + newline + text[node.end-1:]


def roots():
    home = Path.home()
    data = Path(os.getenv("XDG_DATA_HOME") or home / ".local/share")
    seen = set()
    for name, path in [("Steam", data / "Steam"), ("Steam", home / ".steam/debian-installation"),
                       ("Steam", home / ".steam/steam"), ("Steam", home / ".steam/root"),
                       ("Flatpak", home / ".var/app/com.valvesoftware.Steam/data/Steam")]:
        if path.is_dir() and path.resolve() not in seen:
            seen.add(path.resolve())
            yield name, path.resolve()


def games(root):
    base = root / "steamapps"
    folders = {base}
    try:
        libraries = get(parse((base / "libraryfolders.vdf").read_text()), "libraryfolders")
        if libraries and isinstance(libraries.value, dict):
            for key, entries in libraries.value.items():
                if key.isdecimal():
                    entry = entries[0]
                    path = entry.value if isinstance(entry.value, str) else scalar(entry, "path")
                    if path and Path(path).is_absolute():
                        folders.add(Path(path) / "steamapps")
    except (OSError, ValueError):
        pass
    result = {}
    for folder in folders:
        for manifest in folder.glob("appmanifest_*.acf"):
            app = manifest.stem[12:]
            if not re.fullmatch(r"[1-9][0-9]{0,9}", app):
                continue
            try:
                state = get(parse(manifest.read_text()), "appstate")
                if not state or scalar(state, "appid") != app:
                    continue
                title = scalar(state, "name")
                if title and not title.startswith(("Steam Linux Runtime", "Steamworks Common Redistributables", "Proton ")):
                    result[app] = title
            except (OSError, ValueError):
                continue
    return result


def running():
    for proc in Path("/proc").glob("[0-9]*"):
        try:
            if (proc.stat().st_uid == os.getuid()
                    and (proc / "comm").read_text(errors="replace").strip() in ("steam", "steamwebhelper")
                    and b"State:\tZ" not in (proc / "status").read_bytes()):
                return True
        except OSError:
            continue
    return False


GAME_BUSY = "A game is running or starting. Close it and try again."
UNKNOWN = "Prism could not verify that Steam is idle. Exit Steam yourself and try again."


def game_process(name, args, group, env):
    # Unlike the idle inhibitor, this must also cover minimized games and
    # launch wrappers that are still preparing a Proton prefix.
    program = args.split(b"\0", 1)[0]
    if (name in ("gamescope", "steam-launch-wr", "gameoverlayui", "gameoverlayui64")
            or b"SteamLaunch AppId=" in args or program.endswith(b"/steam-launch-wrapper")
            or b"/steamapps/common/" in program or b"/steamapps/compatdata/" in program
            or re.search(rb"steam[-_]app[-_][1-9]", group)):
        return True
    for entry in env.split(b"\0"):
        key, _, value = entry.partition(b"=")
        if key in (b"SteamGameId", b"SteamAppId", b"SteamOverlayGameId", b"STEAM_COMPAT_DATA_PATH") and value not in (b"", b"0"):
            return True
        if key == b"LD_PRELOAD" and b"libgamemodeauto.so" in value:
            return True
        if key == b"WINEPREFIX" and (b"/compatdata/" in value or b"/prismos-proton/programs/" in value):
            return True
    return False


def idle_client(root, procfs=Path("/proc")):
    # Native games may register directly with GameMode without Steam IDs.
    if procfs == Path("/proc") and Path("/usr/bin/gamemoded").exists():
        try:
            count = subprocess.run(
                ["/usr/bin/busctl", "--user", "get-property", "com.feralinteractive.GameMode",
                 "/com/feralinteractive/GameMode", "com.feralinteractive.GameMode", "ClientCount"],
                capture_output=True, timeout=2)
        except (OSError, subprocess.TimeoutExpired):
            raise ValueError(UNKNOWN)
        if count.returncode or not re.fullmatch(rb"i [0-9]+", count.stdout.strip()):
            raise ValueError(UNKNOWN)
        if count.stdout.strip() != b"i 0":
            raise ValueError(GAME_BUSY)
    clients = []
    parents = {}
    unreadable = set()
    for proc in procfs.glob("[0-9]*"):
        try:
            if proc.name == str(os.getpid()) or proc.stat().st_uid != os.getuid():
                continue
            name = (proc / "comm").read_text(errors="replace").strip()
            status = (proc / "status").read_bytes()
            if b"State:\tZ" in status:
                continue
            if name == "steam":
                clients.append(proc)
            parents[proc.name] = status.split(b"PPid:")[1].split()[0].decode()
            args = (proc / "cmdline").read_bytes()
            group = (proc / "cgroup").read_bytes()
            try:
                env = (proc / "environ").read_bytes()
            except PermissionError:
                if name != "steamwebhelper":
                    unreadable.add(proc.name)
                env = b""
            if game_process(name, args, group, env):
                raise ValueError(GAME_BUSY)
        except (FileNotFoundError, ProcessLookupError):
            continue
        except (OSError, IndexError):
            raise ValueError(UNKNOWN)
    if len(clients) != 1:
        raise ValueError(UNKNOWN)
    client = clients[0]
    # Do not shut down another Steam installation or assume an unreadable
    # child of Steam is harmless. Protected unrelated services are normal.
    for pid in unreadable:
        visited = set()
        while pid in parents and pid not in visited:
            if pid == client.name:
                raise ValueError(UNKNOWN)
            visited.add(pid)
            pid = parents[pid]
    try:
        exe = (client / "exe").resolve(strict=True)
    except OSError:
        raise ValueError(UNKNOWN)
    if exe.name != "steam" or not exe.is_relative_to(root):
        raise ValueError(UNKNOWN)
    return client.name


def launcher(kind):
    if kind == "Flatpak":
        if os.access("/usr/bin/flatpak", os.X_OK):
            return ["/usr/bin/flatpak", "run", "com.valvesoftware.Steam"]
    else:
        for path in ("/usr/libexec/prismos/steam-overlay", "/usr/bin/steam", "/usr/games/steam"):
            if os.access(path, os.X_OK):
                return [path]
    raise ValueError("Steam launcher unavailable. Exit Steam yourself and try again.")


def launch(argv):
    return subprocess.Popen(argv, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                            stderr=subprocess.DEVNULL, start_new_session=True)


def change_idle(kind, root, selected, action, options):
    # Serialize requests even when a user leaves and reopens the page.
    lock = os.open(root, os.O_RDONLY | os.O_DIRECTORY)
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        return restart_for_preset(kind, root, selected, action, options)
    finally:
        os.close(lock)


def restart_for_preset(kind, root, selected, action, options):
    change(*selected, action, options, preview=True)
    command = launcher(kind)
    pid = idle_client(root)
    time.sleep(0.35)
    if idle_client(root) != pid:
        raise ValueError(UNKNOWN)
    shutdown = launch(command + ["-shutdown"])
    deadline = time.monotonic() + 35
    while running() or shutdown.poll() is None:
        if time.monotonic() >= deadline:
            raise ValueError("Steam did not finish exiting. Launch options were left unchanged. Check Steam and try again.")
        time.sleep(0.4)
    # Steam rewrites localconfig during shutdown. Read it again after exit,
    # even if preflight already checked the options.
    try:
        change(*selected, action, options)
        message = "Original launch options restored." if action == "restore" else "Preset applied."
    except (OSError, ValueError, TypeError, KeyError):
        message = ("Original launch options could not be restored." if action == "restore"
                   else "Preset not applied.") + " Check your Steam launch options."
    if not running():
        try:
            launch(command)
        except OSError:
            return message + " Reopen Steam manually."
        deadline = time.monotonic() + 15
        while not running():
            if time.monotonic() >= deadline:
                return message + " Steam startup was not confirmed. Check Steam."
            time.sleep(0.4)
    return message + " Steam is running."


def atomic(path, data, check=None):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as file:
        tmp = Path(file.name)
        try:
            file.write(data)
            file.flush()
            os.fsync(file.fileno())
            if check:
                check()
            os.replace(tmp, path)
        finally:
            tmp.unlink(missing_ok=True)


def merge(options, original, app=""):
    # Only known launch tokens may come from the preset. Never evaluate a
    # command from a manifest, a saved preset name or Steam's existing options.
    prefix = options.removesuffix(" %command%")
    allowed = {"PROTON_USE_WINED3D=1", "__GL_SHADER_DISK_CACHE=0", "MANGOHUD=1",
               "/usr/games/gamemoderun", "/usr/bin/gamemoderun"}
    if re.fullmatch(r"[1-9][0-9]{0,9}", app) and recording(app) and "MANGOHUD=1" in prefix.split():
        allowed.add(recording(app))
    if prefix == options or not all(t in allowed or re.fullmatch(r"(?:DXVK|VKD3D)_FRAME_RATE=[1-9][0-9]{0,2}", t)
                                    for t in prefix.split(" ")):
        raise ValueError("Choose at least one supported game option.")
    if not original:
        return options
    if "%command%" not in original:
        return options + " " + original
    if original.count("%command%") != 1:
        raise ValueError("Multiple custom launch commands. Use Copy instead.")
    return original.replace("%command%", "env " + options)


def change(config, app, backup, action, options, preview=False):
    if config.is_symlink() or config.stat().st_uid != os.getuid():
        raise ValueError("Steam settings must be owned by this account.")
    with config.open("rb") as file:
        fcntl.flock(file, fcntl.LOCK_EX | fcntl.LOCK_NB)
        before = file.read()
        text = before.decode("utf-8")
        field = location(text, app)[2]
        current = field.value if field else None
        original = current
        prior = backup.read_bytes() if backup.exists() else None
        if prior is not None:
            saved = json.loads(prior)
            if current != saved["applied"] and current != saved["original"]:
                raise ValueError("Steam launch options changed outside Prism. They were left untouched.")
            original = saved["original"]
        elif action == "restore":
            raise ValueError("No saved launch options for this game.")
        new = original if action == "restore" else merge(options, original, app)
        if preview:
            if current == new and action == "apply":
                raise ValueError("This preset is already applied.")
            return
        if action == "apply" and recording(app) and recording(app) in options.split():
            (log_root() / app).mkdir(mode=0o700, parents=True, exist_ok=True)
        if new != current:
            updated = edit(text, app, new)
            result = location(updated, app)[2]
            if (result.value if result else None) != new:
                raise ValueError("Could not verify the new launch options.")
            def check():
                if running() or config.read_bytes() != before:
                    raise ValueError("Steam started or changed its settings. Exit Steam and retry.")
            check()
            if action == "apply":
                backup.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
                atomic(backup, json.dumps(dict(original=original, applied=new)).encode())
            try:
                atomic(config, updated.encode(), check)
            except (ValueError, OSError):
                if action == "apply":
                    if prior is None:
                        backup.unlink(missing_ok=True)
                    else:
                        atomic(backup, prior)
                raise
        if action == "restore":
            backup.unlink()


def log_root():
    return Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "prism/game-logs"


def recording(app):
    folder = log_root() / app
    if not folder.is_absolute() or not re.fullmatch(r"/[A-Za-z0-9_./-]+", str(folder)):
        return ""
    return f"MANGOHUD_CONFIG=autostart_log=1,log_duration=60,log_interval=100,output_folder={folder}"


def history():
    import csv
    import math
    samples = []
    root = log_root()
    for path in root.glob("[0-9]*/*.csv"):
        try:
            if (not path.parent.name.isdecimal() or path.is_symlink() or path.parent.is_symlink()
                    or not path.is_file() or path.name.endswith("_summary.csv")):
                continue
            stat = path.stat()
            if 0 < stat.st_size <= 8 * 1024 * 1024:
                samples.append((stat.st_mtime, path))
        except OSError:
            continue
    runs = []
    for stamp, path in sorted(samples, reverse=True)[:20]:
        try:
            with path.open(encoding="utf-8-sig", errors="replace") as stream:
                reader = csv.reader(stream)
                for line in reader:
                    keys = [v.strip().lower() for v in line]
                    if "fps" in keys and "frametime" in keys:
                        break
                else:
                    continue
                frames = []
                for line in reader:
                    try:
                        fps, ms = (float(line[keys.index(k)]) for k in ("fps", "frametime"))
                    except (ValueError, IndexError):
                        continue
                    if 0 < fps < 10000 and 0 < ms < 60000:
                        frames.append((fps, ms))
                if frames:
                    times = sorted(ms for _, ms in frames)
                    runs.append(dict(app=path.parent.name, recordedAt=int(stamp), stamp=time.strftime("%Y-%m-%d %H:%M", time.localtime(stamp)),
                                     fps=round(sum(f for f, _ in frames) / len(frames), 1),
                                     ms=round(sum(times) / len(times), 2),
                                     p99=round(times[math.ceil(len(times)*0.99)-1], 2), count=len(times)))
        except (OSError, ValueError, csv.Error):
            continue
    return runs


def other_games():
    """Read launcher indexes only. Never execute commands stored by launchers."""
    import contextlib
    import sqlite3
    home = Path.home()
    config = Path(os.getenv("XDG_CONFIG_HOME") or home / ".config")
    data = Path(os.getenv("XDG_DATA_HOME") or home / ".local/share")
    flat = home / ".var/app"
    for folder in [config / "heroic", flat / "com.heroicgameslauncher.hgl/config/heroic"]:
        for file in [folder / "legendaryConfig/legendary/installed.json",
                     folder / "gog_store/installed.json", folder / "sideload_apps/installed.json"]:
            try:
                if file.stat().st_size > 16777216:
                    continue
                index = json.loads(file.read_text())
                if isinstance(index, dict):
                    index = index.get("installed", index)
                entries = index.values() if isinstance(index, dict) else index
                for game in entries:
                    if isinstance(game, dict) and isinstance(game.get("title"), str):
                        yield "Heroic", game["title"], str(game.get("platform") or "")
            except (OSError, ValueError, TypeError):
                continue
    for folder in [data / "lutris", flat / "net.lutris.Lutris/data/lutris"]:
        path = folder / "pga.db"
        if not path.is_file():
            continue
        try:
            with contextlib.closing(sqlite3.connect(path.as_uri() + "?mode=ro", uri=True, timeout=0.5)) as db:
                db.execute("PRAGMA trusted_schema=OFF")
                for title, runner in db.execute("SELECT name,runner FROM games WHERE installed=1 LIMIT 5000"):
                    if isinstance(title, str):
                        yield "Lutris", title, runner if isinstance(runner, str) else ""
        except (sqlite3.Error, ValueError):
            continue


def compatibility(root):
    """Only report explicit per-title choices. A prefix alone can be stale."""
    result = {}
    try:
        node = parse((root / "config/config.vdf").read_text())
        for key in ("installconfigstore", "software", "valve", "steam", "compattoolmapping"):
            node = get(node, key)
            if not node or not isinstance(node.value, dict):
                return {}
        for app, entries in node.value.items():
            if app.isdecimal() and app != "0" and len(entries) == 1:
                name = scalar(entries[0], "name")
                if name:
                    result[app] = name
    except (ValueError, OSError):
        pass
    return result


def library():
    titles = {}
    entries = []
    for kind, root in roots():
        cache = root / "appcache/librarycache"
        choices = compatibility(root)
        for app, name in games(root).items():
            titles[app] = name
            artwork = ""
            for cover in (cache / app / "header.jpg", cache / (app + "_header.jpg"),
                          cache / app / "library_600x900.jpg", cache / (app + "_library_600x900.jpg")):
                try:
                    if cover.is_file() and cover.resolve().is_relative_to(cache.resolve()):
                        artwork = cover.as_uri()
                        break
                except (OSError, RuntimeError):
                    continue
            entries.append(dict(title=name, app=app, source="Steam" if kind == "Steam" else "Steam · Flatpak",
                                art=artwork, detail=choices.get(app, "")))
    for source, title, detail in sorted(set(other_games())):
        entries.append(dict(title=title, app="", source=source, art="", detail=detail))
    runs = history()
    for run in runs:
        run["title"] = titles.get(run["app"], "Steam App " + run["app"])
    return dict(games=sorted(entries, key=lambda game: game["title"].casefold()), runs=runs,
                folder=log_root().as_uri() if runs else "")


def main(action="", target="", options=""):
    if action == "library":
        return library()
    directory = Path(os.getenv("XDG_STATE_HOME") or Path.home() / ".local/state") / "prism/steam-presets"
    result = dict(accounts=[], running=running())
    selected = None
    for kind, root in roots():
        titles = games(root)
        for config in sorted(root.glob("userdata/*/config/localconfig.vdf")):
            account = config.parent.parent.name
            if not account.isdecimal() or account == "0" or not config.is_file():
                continue
            token = hashlib.sha256(os.fsencode(config)).hexdigest()
            entries = []
            for app, name in sorted(titles.items(), key=lambda item: item[1].casefold()):
                key = token + "-" + app
                backup = directory / (key + ".json")
                entries.append(dict(value=key, app=app, record=recording(app) if kind == "Steam" else "", text=f"{name} ({app})", applied=backup.exists()))
                if target == key:
                    selected = config, app, backup
                    client = kind, root
            result["accounts"].append(dict(value=token, text=f"{kind} · {account}", games=entries, flatpak=kind == "Flatpak"))
    if action:
        try:
            if action not in ("apply", "restore") or not selected:
                raise ValueError("The selected game or account is no longer available.")
            if result["running"]:
                result["message"] = change_idle(*client, selected, action, options)
                result["running"] = running()
            else:
                change(*selected, action, options)
                result["message"] = "Preset applied. Start Steam to play." if action == "apply" else "Original launch options restored."
        except (ValueError, OSError, KeyError, TypeError) as error:
            result["message"] = str(error) if type(error) is ValueError else "Could not safely update Steam settings."
        for account in result["accounts"]:
            for game in account["games"]:
                if game["value"] == target:
                    game["applied"] = selected[2].exists()
    return result


if __name__ == "__main__":
    print(json.dumps(main(*sys.argv[2:])))
