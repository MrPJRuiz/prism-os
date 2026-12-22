/*
    SPDX-FileCopyrightText: 2026 Wild OS Developers <dev@wildos.io>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "restoreapps.h"

#include <main.h>
#include <window.h>
#include <workspace.h>

#include <KConfig>
#include <KConfigGroup>

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QFileInfo>
#include <QProcess>

using namespace std::chrono_literals;

namespace PrismOS
{

namespace
{

const QString Shutdown = QStringLiteral("org.kde.Shutdown");
// Plasma's autostart entry that opens the saved Wayland apps, as systemd
// names the unit it makes for it, and the target that is reached once
// every autostart entry has been started.
const QString RestoreUnit = QStringLiteral("app-org.kde.plasma\\x2dfallback\\x2dsession\\x2drestore@autostart.service");
const QString AutostartTarget = QStringLiteral("xdg-desktop-autostart.target");
// How long to wait for that before going ahead anyway: a sign-in that slow
// has bigger problems than a list of apps.
constexpr int MaxRestorePolls = 90;

// Apps that never come back by themselves at sign-in. Capture opened with
// nothing asked of it starts a new snip, so bringing it back put the snip
// overlay over the new session (#394).
const QStringList NeverRestored{QStringLiteral("org.prismos.screenshot")};

QString withoutDesktop(QString appId)
{
    if (appId.endsWith(QLatin1String(".desktop"))) {
        appId.chop(8);
    }
    return appId.toLower();
}

}

RestoreApps::RestoreApps()
{
    m_settle.setSingleShot(true);
    m_settle.setInterval(2s);
    connect(&m_settle, &QTimer::timeout, this, &RestoreApps::save);

    KWin::Workspace *ws = KWin::workspace();
    connect(ws, &KWin::Workspace::windowAdded, this, [this](KWin::Window *window) {
        connect(window, &KWin::Window::desktopFileNameChanged, this, [this, window] {
            if (counts(window)) {
                schedule();
            }
        });
        connect(window, &KWin::Window::skipTaskbarChanged, this, &RestoreApps::schedule);
        if (!counts(window)) {
            return;
        }
        // A window opening after the sign-out program has gone means the
        // sign-out was called off and the session goes on.
        if (m_ending && !QDBusConnection::sessionBus().interface()->isServiceRegistered(Shutdown)) {
            setEnding(false);
        }
        schedule();
    });
    connect(ws, &KWin::Workspace::windowRemoved, this, [this](KWin::Window *window) {
        if (counts(window)) {
            schedule();
        }
    });

    // Plasma's own sign-out program owns org.kde.Shutdown from the moment
    // someone chooses to sign out, shut down or restart until the session
    // ends or the sign-out is called off. KWin's own session state would say
    // the same, but KWin doesn't let plugins read it.
    m_shutdown = new QDBusServiceWatcher(Shutdown, QDBusConnection::sessionBus(),
                                         QDBusServiceWatcher::WatchForRegistration | QDBusServiceWatcher::WatchForUnregistration, this);
    connect(m_shutdown, &QDBusServiceWatcher::serviceRegistered, this, [this] {
        m_afterShutdown.stop();
        setEnding(true);
    });
    // When the sign-out program goes and KWin is still here a while later
    // with windows open, the sign-out was called off (an app asked to save
    // its work and the person chose to stay). A sign-out that went through
    // has closed every window by then, so nothing is written over the list
    // Plasma made.
    m_afterShutdown.setSingleShot(true);
    m_afterShutdown.setInterval(10s);
    connect(m_shutdown, &QDBusServiceWatcher::serviceUnregistered, this, [this] {
        m_afterShutdown.start();
    });
    connect(&m_afterShutdown, &QTimer::timeout, this, [this] {
        if (openWindows() > 0) {
            setEnding(false);
        }
    });
    m_ending = QDBusConnection::sessionBus().interface()->isServiceRegistered(Shutdown);

    forgetNeverRestored();

    m_restorePoll.setSingleShot(true);
    m_restorePoll.setInterval(2s);
    connect(&m_restorePoll, &QTimer::timeout, this, &RestoreApps::checkRestoreDone);
    checkRestoreDone();
}

RestoreApps::~RestoreApps()
{
    if (m_save) {
        m_save->disconnect(this);
    }
}

// The windows Plasma's list is made from: the ones on the taskbar.
bool RestoreApps::counts(const KWin::Window *window)
{
    return window && window->isClient() && !window->skipTaskbar() && (window->isNormalWindow() || window->isDialog());
}

bool RestoreApps::restoringPreviousLogout()
{
    const KConfig config(QStringLiteral("ksmserverrc"), KConfig::SimpleConfig);
    return config.group(QStringLiteral("General")).readEntry("loginMode", QStringLiteral("restorePreviousLogout"))
        == QLatin1String("restorePreviousLogout");
}

// Plasma's list writers leave out ksmserverrc's excludeApps but its restore
// program doesn't read it, and a list written before this went in may
// already hold such an app. So the list is cleaned here: KWin starts well
// before Plasma's autostart opens the list.
void RestoreApps::forgetNeverRestored()
{
    QStringList never;
    for (const QString &appId : NeverRestored) {
        never << withoutDesktop(appId);
    }
    const KConfig ksmserver(QStringLiteral("ksmserverrc"));
    const QStringList excluded = ksmserver.group(QStringLiteral("General"))
                                     .readEntry("excludeApps", QString())
                                     .split(QRegularExpression(QStringLiteral("[,:]")), Qt::SkipEmptyParts);
    for (const QString &appId : excluded) {
        never << withoutDesktop(appId.trimmed());
    }

    // KSharedConfig::openStateConfig() in Plasma's programs, whose
    // application name is plasmasessionrestore.
    KConfig list(QStringLiteral("plasmasessionrestorestaterc"), KConfig::SimpleConfig, QStandardPaths::GenericStateLocation);
    bool changed = false;
    for (const QString &name : list.groupList()) {
        if (never.contains(withoutDesktop(list.group(name).readEntry("appId", QString())))) {
            list.deleteGroup(name);
            changed = true;
        }
    }
    if (changed) {
        list.sync();
    }
}

int RestoreApps::openWindows() const
{
    const auto windows = KWin::workspace()->windows();
    return std::count_if(windows.cbegin(), windows.cend(), [](const KWin::Window *w) {
        return counts(w) && !w->isDeleted();
    });
}

// Writing the list before Plasma has read it would lose this sign-in's
// apps, so wait for its restore to have run. KWin starts long before it.
void RestoreApps::checkRestoreDone()
{
    QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.systemd1"), QStringLiteral("/org/freedesktop/systemd1"),
                                                       QStringLiteral("org.freedesktop.systemd1.Manager"), QStringLiteral("ListUnitsByNames"));
    call << QStringList{AutostartTarget, RestoreUnit};
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *watcher) {
        watcher->deleteLater();
        const QDBusMessage reply = watcher->reply();
        // No systemd on this bus (a session started some other way): there
        // is no autostart to wait for.
        if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty()) {
            ready();
            return;
        }
        bool targetReached = true;
        bool restoring = false;
        const QDBusArgument units = reply.arguments().constFirst().value<QDBusArgument>();
        units.beginArray();
        while (!units.atEnd()) {
            QString name, description, load, active, sub, following, jobType;
            QDBusObjectPath path, jobPath;
            uint jobId = 0;
            units.beginStructure();
            units >> name >> description >> load >> active >> sub >> following >> path >> jobId >> jobType >> jobPath;
            units.endStructure();
            if (name == AutostartTarget && load == QLatin1String("loaded")) {
                targetReached = active == QLatin1String("active");
            } else if (name == RestoreUnit) {
                restoring = active != QLatin1String("inactive") && active != QLatin1String("failed");
            }
        }
        units.endArray();
        if ((targetReached && !restoring) || ++m_restorePolls >= MaxRestorePolls) {
            ready();
        } else {
            m_restorePoll.start();
        }
    });
}

void RestoreApps::ready()
{
    if (m_ready) {
        return;
    }
    m_ready = true;
    if (restoringPreviousLogout()) {
        emptyX11List();
    }
    schedule();
}

void RestoreApps::emptyX11List()
{
    KConfig config(QStringLiteral("ksmserverrc"), KConfig::SimpleConfig);
    for (const QString &name : {QStringLiteral("Session: saved at previous logout"), QStringLiteral("LegacySession: saved at previous logout")}) {
        KConfigGroup group = config.group(name);
        if (group.readEntry("count", 0) > 0) {
            group.deleteGroup();
            config.group(name).writeEntry("count", 0);
        }
    }
    config.sync();
}

void RestoreApps::setEnding(bool ending)
{
    if (ending == m_ending) {
        return;
    }
    m_ending = ending;
    if (ending) {
        m_settle.stop();
        m_again = false;
        // KConfig writes through a temporary file, so stopping it halfway
        // leaves the list it last wrote.
        if (m_save) {
            m_save->kill();
        }
    } else {
        schedule();
    }
}

void RestoreApps::schedule()
{
    if (m_ready && !m_ending) {
        m_settle.start();
    }
}

void RestoreApps::save()
{
    if (!m_ready || m_ending || !restoringPreviousLogout()) {
        return;
    }
    if (m_save) {
        m_again = true;
        return;
    }
    if (!QFileInfo(QStringLiteral(FALLBACK_SESSION_SAVE)).isExecutable()) {
        return;
    }
    m_save = new QProcess(this);
    m_save->setProcessEnvironment(KWin::kwinApp()->processStartupEnvironment());
    m_save->setProgram(QStringLiteral(FALLBACK_SESSION_SAVE));
    m_save->setStandardOutputFile(QProcess::nullDevice());
    m_save->setStandardErrorFile(QProcess::nullDevice());
    auto done = [this] {
        m_save->deleteLater();
        m_save = nullptr;
        if (m_again) {
            m_again = false;
            schedule();
        }
    };
    connect(m_save, &QProcess::finished, this, done);
    connect(m_save, &QProcess::errorOccurred, this, [this, done](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            done();
        }
    });
    m_save->start();
}

}
