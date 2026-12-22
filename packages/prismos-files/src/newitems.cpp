#include "fileops.h"
#include "format.h"
#include "regionlocale.h"
#include "settings.h"
#include "shortcuts.h"
#include "weblinks.h"

#include <KApplicationTrader>
#include <KDesktopFile>
#include <KConfigGroup>
#include <KIO/CopyJob>
#include <KIO/Global>
#include <KIO/StoredTransferJob>
#include <KProtocolManager>
#include <KService>
#include <QClipboard>
#include <QCollator>
#include <QCoreApplication>
#include <QDir>
#include <QDirIterator>
#include <QFileInfo>
#include <QGuiApplication>
#include <QMimeDatabase>
#include <QProcess>
#include <QStandardPaths>

// The New menu works like the one on Windows: Folder, Shortcut, then one
// entry per kind of document there is an app for. The kinds come from the
// user's Templates folder, the templates other apps install for KDE's New
// menu, the LibreOffice documents when LibreOffice is there, and always a
// text document.

namespace
{
struct Template {
    QString id;
    QString text;
    QString icon;
    QString base;
    QString suffix;
    QString source;
};

bool hasApp(const QString &mime)
{
    return !KApplicationTrader::queryByMimeType(mime).isEmpty();
}

bool hasService(const QStringList &names)
{
    for (const QString &name : names) {
        if (KService::serviceByDesktopName(name)) {
            return true;
        }
    }
    return false;
}

QString stripDots(QString text)
{
    text = text.trimmed();
    while (text.endsWith(QLatin1Char('.')) || text.endsWith(QChar(0x2026))) {
        text.chop(1);
    }
    return text.trimmed();
}

const QStringList &commonNouns()
{
    // The English nouns, for KDE's untranslated template names, and the
    // same nouns in the display language, for the names Files gives.
    static const QStringList nouns = [] {
        static const char *const english[] = {
            QT_TRANSLATE_NOOP("FileOps", "File"), QT_TRANSLATE_NOOP("FileOps", "Document"), QT_TRANSLATE_NOOP("FileOps", "Spreadsheet"),
            QT_TRANSLATE_NOOP("FileOps", "Presentation"), QT_TRANSLATE_NOOP("FileOps", "Drawing"), QT_TRANSLATE_NOOP("FileOps", "Image"),
            QT_TRANSLATE_NOOP("FileOps", "Text"), QT_TRANSLATE_NOOP("FileOps", "Page"), QT_TRANSLATE_NOOP("FileOps", "Formula"),
            QT_TRANSLATE_NOOP("FileOps", "Database"), QT_TRANSLATE_NOOP("FileOps", "Illustration")};
        QStringList list;
        for (const char *noun : english) {
            list.append(QString::fromLatin1(noun));
            const QString local = QCoreApplication::translate("FileOps", noun);
            if (!list.contains(local)) {
                list.append(local);
            }
        }
        return list;
    }();
    return nouns;
}

// "Text document" makes "New text document"; "Write document" keeps its
// capital and makes "New Write document", as Windows names new items.
QString newBase(const QString &text)
{
    const QString first = text.section(QLatin1Char(' '), 0, 0);
    return QCoreApplication::translate("FileOps", "New %1").arg(commonNouns().contains(first) ? text.at(0).toLower() + text.mid(1) : text);
}

QString sentenceCase(const QString &text)
{
    // KDE's template names are title case ("HTML File"); the common nouns
    // in them go lower case so the menu reads in sentence case, while
    // names like LibreOffice or HTML stay as they are.
    static const QStringList nouns = commonNouns();
    QStringList words = text.split(QLatin1Char(' '), Qt::SkipEmptyParts);
    for (int i = 1; i < words.size(); ++i) {
        if (nouns.contains(words.at(i))) {
            words[i] = words.at(i).toLower();
        }
    }
    return words.join(QLatin1Char(' '));
}

// Templates installed for KDE's New menu: a .desktop file with Type=Link
// and URL pointing at the file to copy.
QHash<QString, Template> installedTemplates()
{
    QHash<QString, Template> byMime;
    const QMimeDatabase db;
    const QStringList dirs = QStandardPaths::locateAll(QStandardPaths::GenericDataLocation, QStringLiteral("templates"), QStandardPaths::LocateDirectory);
    for (const QString &dir : dirs) {
        const QStringList files = QDir(dir).entryList({QStringLiteral("*.desktop")}, QDir::Files, QDir::Name);
        for (const QString &file : files) {
            const KDesktopFile desktop(dir + QLatin1Char('/') + file);
            if (desktop.readType() != QLatin1String("Link") || desktop.noDisplay()) {
                continue;
            }
            QString source = desktop.readUrl();
            if (source.isEmpty()) {
                continue;
            }
            if (source.startsWith(QLatin1String("file:"))) {
                source = QUrl(source).toLocalFile();
            } else if (QDir::isRelativePath(source)) {
                source = dir + QLatin1Char('/') + source;
            }
            const QFileInfo info(source);
            // Links, folders and programs are Folder and Shortcut's job.
            if (!info.isFile() || info.suffix() == QLatin1String("desktop")) {
                continue;
            }
            const QMimeType mime = db.mimeTypeForFile(info);
            if (byMime.contains(mime.name())) {
                continue;
            }
            Template t;
            t.text = sentenceCase(stripDots(desktop.readName()));
            t.icon = desktop.readIcon().isEmpty() ? mime.iconName() : desktop.readIcon();
            t.source = info.absoluteFilePath();
            const QString suffix = db.suffixForFileName(info.fileName());
            t.suffix = suffix.isEmpty() ? QString() : QLatin1Char('.') + suffix;
            byMime.insert(mime.name(), t);
        }
    }
    return byMime;
}

QList<Template> templates()
{
    const QMimeDatabase db;
    QHash<QString, Template> installed = installedTemplates();
    QList<Template> list;

    auto builtIn = [&](const QString &id, const QString &text, const QString &mimeName, const QString &suffix) {
        const QMimeType mime = db.mimeTypeForName(mimeName);
        Template t;
        t.id = id;
        t.text = text;
        t.icon = mime.iconName();
        t.base = newBase(text);
        t.suffix = suffix;
        // Use the installed template when there is one; otherwise an empty
        // file, which LibreOffice opens as a new document of that kind.
        const auto it = installed.constFind(mimeName);
        if (it != installed.constEnd()) {
            t.source = it->source;
        }
        installed.remove(mimeName);
        list.append(t);
    };

    if (hasService({QStringLiteral("libreoffice-writer"), QStringLiteral("org.libreoffice.LibreOffice.writer")})) {
        // Write and Tables save as Word and Excel files, so new ones start
        // that way too; an empty file opens as a new document of its kind.
        // LibreOffice's own OpenDocument templates are left out, or they
        // would show beside these under LibreOffice's names.
        builtIn(QStringLiteral("writer"), QCoreApplication::translate("FileOps", "Write document"),
                QStringLiteral("application/vnd.openxmlformats-officedocument.wordprocessingml.document"), QStringLiteral(".docx"));
        installed.remove(QStringLiteral("application/vnd.oasis.opendocument.text"));
    }
    if (hasService({QStringLiteral("libreoffice-calc"), QStringLiteral("org.libreoffice.LibreOffice.calc")})) {
        builtIn(QStringLiteral("calc"), QCoreApplication::translate("FileOps", "Tables spreadsheet"),
                QStringLiteral("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"), QStringLiteral(".xlsx"));
        installed.remove(QStringLiteral("application/vnd.oasis.opendocument.spreadsheet"));
    }
    if (hasService({QStringLiteral("libreoffice-impress"), QStringLiteral("org.libreoffice.LibreOffice.impress")})) {
        builtIn(QStringLiteral("impress"), QCoreApplication::translate("FileOps", "Slides presentation"),
                QStringLiteral("application/vnd.openxmlformats-officedocument.presentationml.presentation"), QStringLiteral(".pptx"));
        installed.remove(QStringLiteral("application/vnd.oasis.opendocument.presentation"));
    }
    builtIn(QStringLiteral("text"), QCoreApplication::translate("FileOps", "Text document"), QStringLiteral("text/plain"), QStringLiteral(".txt"));
    // Anything else that would make a plain text file too is already
    // covered by Text document.
    installed.remove(QStringLiteral("application/x-zerosize"));

    QStringList texts;
    for (const Template &t : std::as_const(list)) {
        texts.append(t.text.toLower());
    }

    for (auto it = installed.constBegin(); it != installed.constEnd(); ++it) {
        Template t = it.value();
        if (t.text.isEmpty() || texts.contains(t.text.toLower()) || !hasApp(it.key())) {
            continue;
        }
        t.id = QStringLiteral("kde:") + t.source;
        t.base = newBase(t.text);
        texts.append(t.text.toLower());
        list.append(t);
    }

    // The user's own Templates folder: each file there is a kind of
    // document, named after the file, as in the Files app on GNOME.
    const QString own = QStandardPaths::writableLocation(QStandardPaths::TemplatesLocation);
    if (!own.isEmpty() && QDir::cleanPath(own) != QDir::homePath()) {
        const QFileInfoList files = QDir(own).entryInfoList(QDir::Files | QDir::Readable, QDir::Name);
        for (const QFileInfo &info : files) {
            const QMimeType mime = db.mimeTypeForFile(info);
            const QString suffix = db.suffixForFileName(info.fileName());
            const QString base = suffix.isEmpty() ? info.fileName() : info.fileName().chopped(suffix.size() + 1);
            if (base.isEmpty() || texts.contains(base.toLower()) || !hasApp(mime.name())) {
                continue;
            }
            Template t;
            t.id = QStringLiteral("own:") + info.absoluteFilePath();
            t.text = base;
            t.icon = mime.iconName();
            t.base = base;
            t.suffix = suffix.isEmpty() ? QString() : QLatin1Char('.') + suffix;
            t.source = info.absoluteFilePath();
            texts.append(base.toLower());
            list.append(t);
        }
    }

    QCollator collator(RegionLocale::collation());
    collator.setCaseSensitivity(Qt::CaseInsensitive);
    std::sort(list.begin(), list.end(), [&collator](const Template &a, const Template &b) {
        return collator.compare(a.text, b.text) < 0;
    });
    return list;
}

// Why what was typed cannot be a shortcut, in words.
QString shortcutError(Shortcuts::Error error, const QString &typed)
{
    switch (error) {
    case Shortcuts::Error::Empty:
        return QCoreApplication::translate("FileOps", "Type where the shortcut should go.");
    case Shortcuts::Error::Missing:
        return QCoreApplication::translate("FileOps", "Prism OS cannot find “%1”. Check the spelling and try again.").arg(typed.trimmed());
    case Shortcuts::Error::Unknown:
        return QCoreApplication::translate("FileOps", "That is not a place or program Prism OS knows. Type a folder or file such as ~/Documents, a web address, or the name of an app.");
    case Shortcuts::Error::None:
        break;
    }
    return {};
}
}

QVariantList FileOps::newFileTypes() const
{
    QVariantList list;
    for (const Template &t : templates()) {
        list.append(QVariantMap{{QStringLiteral("id"), t.id}, {QStringLiteral("text"), t.text}, {QStringLiteral("icon"), t.icon}});
    }
    return list;
}

QUrl FileOps::childUrl(const QUrl &folder, const QString &name) const
{
    QUrl url = folder;
    url.setPath(folder.path() + (folder.path().endsWith(QLatin1Char('/')) ? QString() : QStringLiteral("/")) + name);
    return url;
}

void FileOps::putNew(const QUrl &folder, const QUrl &url, const QByteArray &data, bool rename)
{
    auto job = KIO::storedPut(data, url, -1, KIO::HideProgressInfo);
    connect(job, &KJob::result, this, [this, job, folder, url, rename] {
        if (!job->error()) {
            Q_EMIT created(folder, {url}, rename);
            remember(UndoStep::NewFile, {{QUrl(), url}});
        }
    });
    watchJob(job, QCoreApplication::translate("FileOps", "make a file"));
}

void FileOps::newFile(const QUrl &folder, const QString &id)
{
    for (const Template &t : templates()) {
        if (t.id != id) {
            continue;
        }
        const QUrl url = childUrl(folder, uniqueName(folder, t.base, t.suffix));
        if (t.source.isEmpty()) {
            putNew(folder, url, QByteArray(), true);
            return;
        }
        auto job = KIO::copyAs(QUrl::fromLocalFile(t.source), url, KIO::HideProgressInfo);
        connect(job, &KJob::result, this, [this, job, folder, url] {
            if (!job->error()) {
                Q_EMIT created(folder, {url}, true);
                remember(UndoStep::NewFile, {{QUrl(), url}});
            }
        });
        watchJob(job, QCoreApplication::translate("FileOps", "make a file"));
        return;
    }
    Q_EMIT failed(QCoreApplication::translate("FileOps", "That kind of document cannot be made any more. The app for it may have been removed."));
}

QVariantMap FileOps::checkShortcut(const QString &target) const
{
    const Shortcuts::Target t = Shortcuts::resolve(target);
    return {{QStringLiteral("ok"), t.error == Shortcuts::Error::None}, {QStringLiteral("error"), shortcutError(t.error, target)},
            {QStringLiteral("name"), t.name}, {QStringLiteral("icon"), t.icon}};
}

QVariantMap FileOps::clipboardLocation() const
{
    QString text;
    const WebLinks::Link link = Shortcuts::location(QGuiApplication::clipboard()->mimeData(), &text);
    return {{QStringLiteral("text"), text}, {QStringLiteral("name"), link.title}};
}

void FileOps::newShortcut(const QUrl &folder, const QString &target, const QString &name)
{
    const Shortcuts::Target t = Shortcuts::resolve(target);
    if (t.error != Shortcuts::Error::None) {
        Q_EMIT failed(shortcutError(t.error, target));
        return;
    }
    putShortcuts({{folder, t, name.trimmed().isEmpty() ? t.name : name.trimmed()}});
}

void FileOps::createShortcuts(const QList<QUrl> &urls, const QUrl &folder)
{
    QList<NewShortcut> list;
    for (const QUrl &url : urls) {
        const Shortcuts::Target t = Shortcuts::forUrl(url);
        QString name = t.name;
        if (t.copyOf.isEmpty()) {
            // As the item is named on screen, extension and all if shown.
            const QString file = url.adjusted(QUrl::StripTrailingSlash).fileName();
            const bool isDir = url.isLocalFile() && QFileInfo(url.toLocalFile()).isDir();
            if (!file.isEmpty()) {
                name = Format::visibleName(file, isDir, Settings::instance()->showExtensions());
            }
        }
        //: The name of a new shortcut to %1, as Windows names one.
        name = QCoreApplication::translate("FileOps", "%1 - Shortcut").arg(name);
        list.append({folder.isEmpty() ? KIO::upUrl(url) : folder, t, name});
    }
    putShortcuts(list);
}

void FileOps::putShortcuts(const QList<NewShortcut> &list)
{
    // Every item of one command is one thing done: selected together, and
    // taken back together.
    auto made = std::make_shared<QList<QUrl>>();
    auto left = std::make_shared<qsizetype>(list.size());
    const auto finish = [this, made, left] {
        if (--*left > 0 || made->isEmpty()) {
            return;
        }
        QMap<QUrl, QList<QUrl>> folders;
        for (const QUrl &url : std::as_const(*made)) {
            folders[KIO::upUrl(url)].append(url);
        }
        for (auto it = folders.cbegin(); it != folders.cend(); ++it) {
            Q_EMIT created(it.key().adjusted(QUrl::StripTrailingSlash), it.value(), false);
        }
        QList<QPair<QUrl, QUrl>> undoable;
        for (const QUrl &url : std::as_const(*made)) {
            undoable.append({QUrl(), url});
        }
        remember(UndoStep::NewShortcut, undoable);
    };
    for (const NewShortcut &item : list) {
        QString base = Shortcuts::fileBase(item.name);
        if (base.isEmpty()) {
            base = Shortcuts::fileBase(item.target.name);
        }
        if (base.isEmpty()) {
            base = QCoreApplication::translate("FileOps", "Shortcut");
        }
        QUrl url;
        QString name = item.name;
        for (int n = 1; url.isEmpty() || m_writing.contains(url) || (url.isLocalFile() && QFileInfo::exists(url.toLocalFile())); ++n) {
            // The number goes on the name shown too, or two shortcuts would
            // look the same.
            const QString number = n == 1 ? QString() : QStringLiteral(" (%1)").arg(n);
            url = childUrl(item.folder, base + number + QStringLiteral(".desktop"));
            name = item.name + number;
        }
        m_writing.insert(url);
        const WebLinks::Link link{item.target.url, name};
        const bool web = !item.target.fromFile && item.target.copyOf.isEmpty() && item.target.argv.isEmpty() && WebLinks::isWeb(link.url);
        const QByteArray data = Shortcuts::entry(item.target, name);
        auto job = KIO::storedPut(data, url, item.target.trusted ? 0755 : -1, KIO::HideProgressInfo);
        connect(job, &KJob::result, this, [this, job, url, link, web, made, finish] {
            m_writing.remove(url);
            if (!job->error()) {
                made->append(url);
                if (web && url.isLocalFile()) {
                    WebLinks::fetchIcon(link, url.toLocalFile());
                }
            }
            finish();
        });
        watchJob(job, QCoreApplication::translate("FileOps", "make a file"));
    }
}

bool FileOps::pasteWeb(const QUrl &folder)
{
    const WebLinks::Link link = Shortcuts::webLink(QGuiApplication::clipboard()->mimeData());
    if (link.url.isEmpty()) {
        return false;
    }
    if (KProtocolManager::supportsWriting(folder)) {
        putShortcuts({{folder, Shortcuts::forWeb(link.url), WebLinks::fileBase(link)}});
    }
    return true;
}

bool FileOps::hasWebLink() const
{
    // Looked up once for each thing copied: it means reading the text from
    // the app that has it.
    if (!m_webLink.has_value()) {
        m_webLink = !Shortcuts::webLink(QGuiApplication::clipboard()->mimeData()).url.isEmpty();
    }
    return *m_webLink;
}

QStringList FileOps::webFormats() const
{
    return WebLinks::formats();
}

bool FileOps::dropWeb(const QVariantMap &data, const QUrl &folder)
{
    WebLinks::Data raw;
    for (auto it = data.constBegin(); it != data.constEnd(); ++it) {
        const QVariant &value = it.value();
        raw.insert(it.key(), value.typeId() == QMetaType::QString ? value.toString().toUtf8() : value.toByteArray());
    }
    const QList<WebLinks::Link> links = WebLinks::fromData(raw);
    if (links.isEmpty() || (folder.isLocalFile() && !QFileInfo(folder.toLocalFile()).isDir())) {
        return false;
    }
    if (folder.scheme() == QLatin1String("trash")) {
        return true;
    }
    if (!KProtocolManager::supportsWriting(folder)) {
        return false;
    }
    QList<QUrl> pictures;
    QStringList taken;
    for (const WebLinks::Link &link : links) {
        if (WebLinks::isPicture(link.url)) {
            pictures.append(link.url);
            continue;
        }
        const QString base = WebLinks::fileBase(link);
        QString name = uniqueName(folder, base, QStringLiteral(".desktop"));
        for (int n = 2; taken.contains(name); ++n) {
            name = uniqueName(folder, QStringLiteral("%1 (%2)").arg(base).arg(n), QStringLiteral(".desktop"));
        }
        taken.append(name);
        const QUrl url = childUrl(folder, name);
        auto job = KIO::storedPut(WebLinks::desktopEntry(link), url, -1, KIO::HideProgressInfo);
        connect(job, &KJob::result, this, [this, job, folder, url, link] {
            if (job->error()) {
                return;
            }
            Q_EMIT created(folder, {url}, false);
            remember(UndoStep::NewShortcut, {{QUrl(), url}});
            if (url.isLocalFile()) {
                WebLinks::fetchIcon(link, url.toLocalFile());
            }
        });
        watchJob(job, QCoreApplication::translate("FileOps", "make a file"));
    }
    if (!pictures.isEmpty()) {
        transfer(pictures, folder, false);
    }
    return true;
}
