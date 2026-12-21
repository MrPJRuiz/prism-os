#!/usr/bin/python3
"""Read-only, post-Settings check against the staged Debian package manifest."""
import json
import subprocess
import sys
from pathlib import Path


def read(*argv):
    return subprocess.check_output(argv, text=True).strip()


def verify(manifest):
    errors = []
    if not manifest["packages"] or "prismos-base" not in manifest["packages"]:
        raise ValueError("Missing base package")
    for name, version in manifest["packages"].items():
        result = read("dpkg-query", "-W", "-f=${Status} ${Version}", "--", name)
        print(name, result)
        if result != f"install ok installed {version}":
            errors.append(f"Expected {name} {version}")
    notes = json.loads(Path("/usr/share/prismos/notes.json").read_bytes())
    if notes["builds"][0]["build"] != manifest["build"]:
        errors.append("Installed release notes do not match the update")
    audit = read("dpkg", "--audit")
    if audit:
        errors.append(audit)
    subprocess.run(["apt-get", "-s", "check"], check=True)
    if errors:
        raise RuntimeError("\n".join(errors))
    print("Verified Prism OS build", manifest["build"])


if __name__ == "__main__":
    try:
        verify(json.loads(Path(sys.argv[1]).read_bytes()))
    except (OSError, ValueError, KeyError, IndexError, RuntimeError, subprocess.CalledProcessError) as error:
        sys.exit(f"{error}\nReview Settings > Updates > Update history. "
                 "If needed, use System > Recovery > Restore points > Go back.")
