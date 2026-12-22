#pragma once

#include <KProtocolManager>
#include <QDir>
#include <QFileInfo>
#include <QList>
#include <QUrl>
#include <QVariantMap>

// What the menu of a drag made with the right button offers, as on Windows:
// Copy here, Move here and Create shortcuts here, with what a drag with the
// left button would do in bold.
//
// The same file is in prismos-files and prismos-desktop-view, so a drag gives
// the same menu wherever it ends. Change the two together.
namespace DropMenu
{
// Whether something can be taken away from where it is: a local item leaves
// a folder that can be written to, anything else a place that lets items be
// moved or deleted. The same test Dolphin makes.
inline bool canLeave(const QUrl &url)
{
    if (url.isLocalFile()) {
        const QString path = QDir::cleanPath(url.toLocalFile());
        return path != QLatin1String("/") && QFileInfo(QFileInfo(path).path()).isWritable();
    }
    // KIO can delete over HTTP, for WebDAV, but nobody can move a web page.
    if (url.scheme() == QLatin1String("http") || url.scheme() == QLatin1String("https")) {
        return false;
    }
    return KProtocolManager::supportsMoving(url) || KProtocolManager::supportsDeleting(url);
}

inline QVariantMap choices(const QList<QUrl> &urls, const QUrl &folder, bool wouldMove)
{
    const bool bin = folder.scheme() == QLatin1String("trash");
    bool any = false;
    bool leave = true;
    bool link = !bin;
    for (const QUrl &url : urls) {
        if (!url.isValid() || url.scheme().isEmpty()) {
            continue;
        }
        leave = leave && canLeave(url);
        // Something in the Recycle Bin is on its way out, and a shortcut to
        // it would soon open nothing.
        link = link && url.scheme() != QLatin1String("trash");
        // A folder cannot go into itself.
        any = any || !(url.matches(folder, QUrl::StripTrailingSlash) || url.isParentOf(folder));
    }
    const bool move = any && leave;
    const bool copy = any && !bin;
    return {{QStringLiteral("copy"), copy},
            {QStringLiteral("move"), move},
            {QStringLiteral("link"), link && !urls.isEmpty()},
            {QStringLiteral("bin"), bin},
            {QStringLiteral("preferred"), move && (wouldMove || bin) ? QStringLiteral("move") : copy ? QStringLiteral("copy") : QString()}};
}
}
