#pragma once

#include <QList>
#include <QStandardPaths>
#include <QString>

// Desktop, Downloads and the rest: the folders Files pins to the sidebar
// to begin with, in File Explorer's order. Once pinned they are ordinary
// pins that can be moved or unpinned; these keep their names and icons
// wherever they show up.
struct StandardFolder {
    QStandardPaths::StandardLocation location;
    // In the PlacesModel context, as the sidebar has always named them.
    const char *name;
    // The sidebar's line icon and the theme icon Home's tiles use.
    const char *lineIcon;
    const char *themeIcon;
};

const QList<StandardFolder> &standardFolders();

// Where one of them is, cleaned, or empty when it is unset or is the home
// folder itself (common for Desktop on minimal setups).
QString standardFolderPath(QStandardPaths::StandardLocation location);

// The standard folder at a path, or nullptr for any other folder.
const StandardFolder *standardFolderAt(const QString &path);

// The translated name of a standard folder.
QString standardFolderName(const StandardFolder &folder);
