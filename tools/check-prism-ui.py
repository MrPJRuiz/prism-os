"""Reject stale QML modules before packaging the desktop or either live image."""

from pathlib import Path
import sys

source = Path(__file__).resolve().parents[1] / "packages/prismos-ui/qml"
required = {path.name for path in source.glob("*.qml")}
if not required:
    sys.exit(f"No PrismOS.UI components found under {source}")

for directory in sys.argv[1:]:
    module = Path(directory)
    plugin = module / "libprismosui.so"
    if not plugin.is_file() or not plugin.stat().st_size:
        sys.exit(f"Missing PrismOS.UI plugin at {plugin}")
    # Components are embedded in the plugin. The generated module index
    # lists their file names, including those with a singleton prefix.
    lines = (module / "qmldir").read_text().splitlines()
    exported = {line.split()[-1] for line in lines if line.strip() and not line.startswith("#")}
    missing = sorted(required - exported)
    if missing:
        sys.exit(f"Rebuild {module} with current prismos-ui. Missing {', '.join(missing)}")
