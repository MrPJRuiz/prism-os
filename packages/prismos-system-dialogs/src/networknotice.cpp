#include "networknotice.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QFile>
#include <QProcess>
#include <QStandardPaths>
#include <QVariantMap>

namespace
{
const QString notifications = QStringLiteral("org.freedesktop.Notifications");
const QString notificationsPath = QStringLiteral("/org/freedesktop/Notifications");
}

NetworkNotice::NetworkNotice(QObject *address, QObject *parent)
    : QObject(parent)
    , m_address(address)
    , m_saidFile(QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation) + QStringLiteral("/prismos-network-address-said"))
{
    // Kept for this session in case the service starts again.
    QFile file(m_saidFile);
    if (file.open(QIODevice::ReadOnly)) {
        m_said = QString::fromUtf8(file.readAll()).trimmed();
    }
    QDBusConnection session = QDBusConnection::sessionBus();
    session.connect(notifications, notificationsPath, notifications, QStringLiteral("ActionInvoked"), this, SLOT(actionInvoked(uint, QString)));
    session.connect(notifications, notificationsPath, notifications, QStringLiteral("NotificationClosed"), this, SLOT(closed(uint, uint)));
    connect(m_address, SIGNAL(changed()), this, SLOT(update()));
    update();
}

void NetworkNotice::update()
{
    const QVariantMap problem = m_address->property("problem").toMap();
    if (problem.isEmpty()) {
        m_asked = false;
        if (m_id != 0) {
            auto message = QDBusMessage::createMethodCall(notifications, notificationsPath, notifications, QStringLiteral("CloseNotification"));
            message << m_id;
            QDBusConnection::sessionBus().asyncCall(message);
            m_id = 0;
        }
        return;
    }
    if (m_address->property("trying").toBool()) {
        return;
    }
    const QString key = problem.value(QStringLiteral("uuid")).toString() + QLatin1Char(' ') + problem.value(QStringLiteral("episode")).toString();
    if (key == m_said && !m_asked) {
        return;
    }
    m_asked = false;
    show(key);
}

void NetworkNotice::show(const QString &problem)
{
    m_said = problem;
    QFile file(m_saidFile);
    if (file.open(QIODevice::WriteOnly)) {
        file.write(problem.toUtf8());
    }
    auto message = QDBusMessage::createMethodCall(notifications, notificationsPath, notifications, QStringLiteral("Notify"));
    const QStringList actions{QStringLiteral("default"), QString(), QStringLiteral("retry"), m_address->property("actionText").toString()};
    const QVariantMap hints{{QStringLiteral("desktop-entry"), QStringLiteral("org.prismos.settings")}};
    // Stays until it is answered or the network works.
    message << QStringLiteral("Prism OS") << m_id << QStringLiteral("network-wireless-disconnected") << m_address->property("title").toString()
            << m_address->property("text").toString().toHtmlEscaped() << actions << hints << int(0);
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher] {
        watcher->deleteLater();
        const QDBusPendingReply<uint> reply = *watcher;
        if (reply.isValid()) {
            m_id = reply.value();
            // It may have come right in the meantime.
            update();
        }
    });
}

void NetworkNotice::actionInvoked(uint id, const QString &key)
{
    if (id == 0 || id != m_id) {
        return;
    }
    if (key == QLatin1String("retry")) {
        m_asked = true;
        QMetaObject::invokeMethod(m_address, "retry");
    } else {
        QProcess::startDetached(QStringLiteral("prismos-settings"), {QStringLiteral("--page"), QStringLiteral("network")});
    }
}

void NetworkNotice::closed(uint id, uint)
{
    if (id == m_id) {
        m_id = 0;
    }
}
