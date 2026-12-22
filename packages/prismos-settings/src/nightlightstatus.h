#pragma once

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QQmlEngine>
#include <QVariantMap>

// Plasma versions before 6.8 do not all ship the QML DBus.Properties
// helper. Watch KWin directly on both runtimes, only while the page is open.
class NightLightStatus : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QVariantMap properties READ properties NOTIFY propertiesChanged)

public:
    explicit NightLightStatus(QObject *parent = nullptr) : QObject(parent)
    {
        auto bus = QDBusConnection::sessionBus();
        bus.connect(service, path, dbusProperties, QStringLiteral("PropertiesChanged"),
                    this, SLOT(changed(QString,QVariantMap,QStringList)));
        refresh();
    }

    QVariantMap properties() const { return values; }

Q_SIGNALS:
    void propertiesChanged();

private Q_SLOTS:
    void changed(const QString &iface, const QVariantMap &, const QStringList &)
    {
        if (iface == nightLight)
            refresh();
    }

private:
    void refresh()
    {
        auto request = QDBusMessage::createMethodCall(service, path, dbusProperties, QStringLiteral("GetAll"));
        request << nightLight;
        auto *call = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(request), this);
        connect(call, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *watcher) {
            QDBusPendingReply<QVariantMap> reply = *watcher;
            watcher->deleteLater();
            if (!reply.isError()) {
                values = reply.value();
                Q_EMIT propertiesChanged();
            }
        });
    }

    const QString service = QStringLiteral("org.kde.KWin");
    const QString path = QStringLiteral("/org/kde/KWin/NightLight");
    const QString dbusProperties = QStringLiteral("org.freedesktop.DBus.Properties");
    const QString nightLight = QStringLiteral("org.kde.KWin.NightLight");
    QVariantMap values;
};
