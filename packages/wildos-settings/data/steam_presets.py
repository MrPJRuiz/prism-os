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
        if key == b"WINEPREFIX" and (b"/compatdata/" in value or b"/wildos-proton/programs/" in value):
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
        for path in ("/usr/libexec/wildos/steam-overlay", "/usr/bin/steam", "/usr/games/steam"):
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


def merge(options, original):
    # Only known launch tokens may come from the preset. Never evaluate a
    # command from a manifest, a saved preset name or Steam's existing options.
    prefix = options.removesuffix(" %command%")
    allowed = {"PROTON_USE_WINED3D=1", "__GL_SHADER_DISK_CACHE=0", "MANGOHUD=1",
               "/usr/games/gamemoderun", "/usr/bin/gamemoderun"}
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
        new = original if action == "restore" else merge(options, original)
        if preview:
            if current == new and action == "apply":
                raise ValueError("This preset is already applied.")
            return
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


def main(action="", target="", options=""):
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
                entries.append(dict(value=key, text=f"{name} ({app})", applied=backup.exists()))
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
