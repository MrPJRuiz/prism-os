#include "standardfolders.h"

#include <QCoreApplication>
#include <QDir>

const QList<StandardFolder> &standardFolders()
{
    static const QList<StandardFolder> folders{
        {QStandardPaths::DesktopLocation, QT_TRANSLATE_NOOP("PlacesModel", "Desktop"), "desktop", "user-desktop,folder"},
        {QStandardPaths::DownloadLocation, QT_TRANSLATE_NOOP("PlacesModel", "Downloads"), "download", "folder-download,folder"},
        {QStandardPaths::DocumentsLocation, QT_TRANSLATE_NOOP("PlacesModel", "Documents"), "document", "folder-documents,folder"},
        {QStandardPaths::PicturesLocation, QT_TRANSLATE_NOOP("PlacesModel", "Pictures"), "pictures", "folder-pictures,folder"},
        {QStandardPaths::MusicLocation, QT_TRANSLATE_NOOP("PlacesModel", "Music"), "music", "folder-music,folder"},
        {QStandardPaths::MoviesLocation, QT_TRANSLATE_NOOP("PlacesModel", "Videos"), "videos", "folder-videos,folder"},
    };
    return folders;
}

QString standardFolderPath(QStandardPaths::StandardLocation location)
{
    const QString path = QStandardPaths::writableLocation(location);
    if (path.isEmpty()) {
        return {};
    }
    const QString clean = QDir::cleanPath(path);
    return clean == QDir::cleanPath(QDir::homePath()) ? QString() : clean;
}

const StandardFolder *standardFolderAt(const QString &path)
{
    const QString clean = QDir::cleanPath(path);
    for (const StandardFolder &folder : standardFolders()) {
        const QString standard = standardFolderPath(folder.location);
        if (!standard.isEmpty() && standard == clean) {
            return &folder;
        }
    }
    return nullptr;
}

QString standardFolderName(const StandardFolder &folder)
{
    return QCoreApplication::translate("PlacesModel", folder.name);
}
