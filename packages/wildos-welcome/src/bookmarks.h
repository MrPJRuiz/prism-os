#pragma once

#include <QList>
#include <QString>

struct BrowserProfile {
    QString browser;
    QString path;
};

// Edge, Chrome and Chromium all keep bookmarks in the same Chromium JSON file,
// so Windows bookmarks can go straight into Chromium's own file as a folder
// per browser, with fresh ids so nothing clashes.
namespace Bookmarks
{
QList<BrowserProfile> findWindowsProfiles(const QString &windowsHome);
bool chromiumInstalled();
bool chromiumRunning();
QString chromiumBookmarksFile();

// Adds a "From Edge" or "From Chrome" folder to Chromium's bookmarks bar for
// each browser found. Returns the number of bookmarks added, or -1 if
// Chromium's file could not be written. Chromium must not be running, or it
// would write its own copy over ours when it closes.
int importInto(const QString &chromiumFile, const QList<BrowserProfile> &profiles);
}

// Browsing history comes across too: Edge and Chrome keep it in the same
// Chromium SQLite file as Chromium, beside the bookmarks.
namespace History
{
QString chromiumHistoryFile();

// Creates Chromium's profile by starting Chromium once without a window, for when
// Chromium has never been opened and so has no history file to add to.
bool createChromiumProfile();

// Adds every web page from each profile's history that Chromium doesn't
// already have, with its visits. Returns the number of pages added, or -1
// if Chromium's history could not be written. Chromium must not be running: it
// keeps the file locked.
int importInto(const QString &chromiumHistory, const QList<BrowserProfile> &profiles);
}
