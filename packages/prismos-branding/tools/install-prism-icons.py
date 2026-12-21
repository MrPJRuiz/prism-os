"""Overlay Prism artwork on the scalable tree shared by both desktop themes."""
from pathlib import Path
import shutil
import sys


ART = Path(__file__).resolve().parents[1] / "icons/prism"
ICONS = {
    "apps": {
        "Prism": "prismos",
        # Resolve both names here before KDE falls back to the "prismos" logo.
        "TaskView": "prismos-task-view prismos-task-view-light",
        "Files": "system-file-manager org.prismos.files org.kde.dolphin dolphin",
        "Browser": "internet-web-browser web-browser",
        "Chromium": "chromium chromium-browser org.chromium.Chromium",
        "Store": "org.prismos.store system-software-install org.kde.discover plasmadiscover",
        "Settings": "preferences-system org.prismos.settings systemsettings org.kde.systemsettings",
        "Terminal": "utilities-terminal org.prismos.terminal prismos-terminal konsole org.kde.konsole",
        "Games": "applications-games games",
        "Photos": "multimedia-photo-viewer gwenview org.kde.gwenview",
        "Music": "multimedia-audio-player org.prismos.music prismos-music elisa org.kde.elisa",
        "Videos": "multimedia-video-player org.prismos.videos prismos-videos haruna org.kde.haruna dragonplayer org.kde.dragonplayer",
        "Mail": "internet-mail org.prismos.mail",
        "Updates": "system-software-update software-update-available",
    },
    "places": {
        "Home": "user-home folder-home",
        "Files": "folder folder-open",
        "Documents": "folder-documents",
        "Downloads": "folder-download folder-downloads",
        "Photos": "folder-pictures",
        "Music": "folder-music",
        "Videos": "folder-videos",
        "Games": "folder-games",
        "Trash": "user-trash",
        "TrashFull": "user-trash-full",
    },
    "mimetypes": {"Files": "inode-directory", "Documents": "text-x-generic text-plain"},
}


def install(root):
    for context, icons in ICONS.items():
        directory = root / context
        directory.mkdir(parents=True, exist_ok=True)
        for artwork, names in icons.items():
            for name in names.split():
                target = directory / (name + ".svg")
                # Generated aliases may be symlinks. Replace just this name.
                target.unlink(missing_ok=True)
                shutil.copyfile(ART / (artwork + ".svg"), target)


if __name__ == "__main__":
    install(Path(sys.argv[1]))
