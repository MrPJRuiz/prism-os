#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QQmlEngine>
#include <QTimer>
#include <QVariantMap>

// A network this PC joined that never gave it an address, so it looks
// connected and nothing loads. prismos-settings' prismos-network finds it and
// keeps /run/prismos/network-address.json; the network icon and flyout,
// Settings and the notification all read it here, so they say the same
// thing in the same words.
class NetworkAddress : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    // {uuid, name, device, wifi, refused, episode}, or empty when every
    // network is fine. The episode stays the same for as long as it is the
    // same problem.
    Q_PROPERTY(QVariantMap problem READ problem NOTIFY changed)
    Q_PROPERTY(bool missing READ missing NOTIFY changed)
    Q_PROPERTY(QString title READ title NOTIFY changed)
    Q_PROPERTY(QString text READ text NOTIFY changed)
    // Try again, or Trying again while it does.
    Q_PROPERTY(QString actionText READ actionText NOTIFY changed)
    // Reconnecting, because retry() was called here.
    Q_PROPERTY(bool trying READ trying NOTIFY changed)
    // prismos-network's file, for tests.
    Q_PROPERTY(QString path READ path WRITE setPath NOTIFY changed)

public:
    explicit NetworkAddress(QObject *parent = nullptr);

    QVariantMap problem() const { return m_problem; }
    bool missing() const { return !m_problem.isEmpty(); }
    QString title() const;
    QString text() const;
    QString actionText() const;
    bool trying() const { return m_trying.isActive(); }
    QString path() const { return m_path; }
    void setPath(const QString &path);

    Q_INVOKABLE void retry();

Q_SIGNALS:
    void changed();

private:
    void watch();
    void read();

    QString m_path;
    QFileSystemWatcher m_watcher;
    QTimer m_settle;
    QTimer m_trying;
    QVariantMap m_problem;
};
