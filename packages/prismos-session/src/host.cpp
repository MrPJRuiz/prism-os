#include "host.h"
#include "prismos-session-part.h"

#include <QDir>
#include <QEvent>
#include <QGuiApplication>
#include <QLoggingCategory>
#include <QQmlContext>
#include <QQmlEngine>
#include <QWindow>

Q_LOGGING_CATEGORY(lcSession, "prismos.session")

Host::Host(QQmlEngine *engine, QObject *parent)
    : QObject(parent)
    , m_engine(engine)
{
}

void Host::loadAll()
{
    const QDir dir(QStringLiteral(PRISMOS_SESSION_PARTS_DIR));
    const QStringList files = dir.entryList({QStringLiteral("*.so")}, QDir::Files, QDir::Name);
    for (const QString &file : files) {
        const QString name = file.chopped(3);
        auto *library = new QLibrary(dir.filePath(file), this);
        // A part's Qt Quick types and resources must stay registered for
        // the whole session, and its symbols must not clash with another
        // part's.
        library->setLoadHints(QLibrary::PreventUnloadHint);
        auto load = reinterpret_cast<PrismOSPartLoad>(library->resolve("prismos_part_load"));
        Part part;
        part.library = library;
        part.start = reinterpret_cast<PrismOSPartStart>(library->resolve("prismos_part_start"));
        part.stop = reinterpret_cast<PrismOSPartStop>(library->resolve("prismos_part_stop"));
        if (!load || !part.start || !part.stop) {
            qCWarning(lcSession) << "not a part:" << file << library->errorString();
            continue;
        }
        m_parts.insert(name, part);
        load(m_engine);
        qCInfo(lcSession) << "loaded part" << name;
    }
}

bool Host::StartPart(const QString &name)
{
    const auto it = m_parts.constFind(name);
    if (it == m_parts.constEnd()) {
        return false;
    }
    return it->start();
}

void Host::StopPart(const QString &name)
{
    const auto it = m_parts.constFind(name);
    if (it != m_parts.constEnd()) {
        it->stop();
    }
}

// Qt's Wayland plugin names a window's surface with the application's
// desktop file name, read each time the window is shown, just after its
// show event. KWin's effects and rules and the shell know the parts'
// windows by the app ids they had as programs of their own
// (org.prismos.clipboard, org.prismos.edgewidgets), so each window is shown
// under its part's: the part names itself in the QML context its windows
// are made in.
bool Host::eventFilter(QObject *watched, QEvent *event)
{
    if (event->type() == QEvent::Show && watched->isWindowType()) {
        QString id = QStringLiteral("org.prismos.session");
        for (QQmlContext *context = qmlContext(watched); context; context = context->parentContext()) {
            const QString part = context->contextProperty(QStringLiteral("prismosPart")).toString();
            if (!part.isEmpty()) {
                id = QStringLiteral("org.prismos.") + part;
                break;
            }
        }
        qCDebug(lcSession) << "showing" << static_cast<QWindow *>(watched)->title() << "as" << id;
        if (QGuiApplication::desktopFileName() != id) {
            QGuiApplication::setDesktopFileName(id);
        }
    }
    return QObject::eventFilter(watched, event);
}

QStringList Host::Parts() const
{
    return m_parts.keys();
}
