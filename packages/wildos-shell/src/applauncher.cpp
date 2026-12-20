#include "applauncher.h"

#include <KWaylandExtras>
#include <KWindowSystem>

#include <QProcess>
#include <QQuickItem>
#include <QQuickWindow>
#include <QStandardPaths>
#include <QTimer>
#include <QUuid>

#include <memory>

namespace
{
void run(const QStringList &command, const QString &appId, const QString &token)
{
    if (command.isEmpty()) {
        return;
    }
    QProcess process;
    // In a scope of its own named after the app, as kstart and Start's app
    // list start apps, so the app is not counted as part of the shell and
    // outlives a shell restart. A scope runs the command in this process's
    // environment, which carries the token.
    const QString systemdRun = QStandardPaths::findExecutable(QStringLiteral("systemd-run"));
    if (!systemdRun.isEmpty() && !appId.isEmpty()) {
        process.setProgram(systemdRun);
        process.setArguments(QStringList{QStringLiteral("--user"), QStringLiteral("--scope"), QStringLiteral("--quiet"),
                                         QStringLiteral("--unit=app-%1-%2.scope").arg(appId, QUuid::createUuid().toString(QUuid::Id128)),
                                         QStringLiteral("--")}
                             + command);
    } else {
        process.setProgram(command.first());
        process.setArguments(command.mid(1));
    }
    QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    env.remove(QStringLiteral("XDG_ACTIVATION_TOKEN"));
    if (!token.isEmpty()) {
        env.insert(QStringLiteral("XDG_ACTIVATION_TOKEN"), token);
    }
    process.setProcessEnvironment(env);
    process.startDetached();
}
}

AppLauncher::AppLauncher(QObject *parent)
    : QObject(parent)
{
}

void AppLauncher::start(QQuickItem *from, const QString &appId, const QStringList &command)
{
    QWindow *window = from ? from->window() : nullptr;
    if (!window || !KWindowSystem::isPlatformWayland()) {
        run(command, appId, QString());
        return;
    }
    const quint32 serial = KWaylandExtras::lastInputSerial(window);
    auto done = std::make_shared<bool>(false);
    auto connection = std::make_shared<QMetaObject::Connection>();
    *connection = connect(KWaylandExtras::self(), &KWaylandExtras::xdgActivationTokenArrived, this,
                          [done, connection, serial, command, appId](int arrived, const QString &token) {
                              if (*done || quint32(arrived) != serial) {
                                  return;
                              }
                              *done = true;
                              QObject::disconnect(*connection);
                              run(command, appId, token);
                          });
    QTimer::singleShot(1000, this, [done, connection, command, appId] {
        if (*done) {
            return;
        }
        *done = true;
        QObject::disconnect(*connection);
        run(command, appId, QString());
    });
    KWaylandExtras::requestXdgActivationToken(window, serial, appId);
}
