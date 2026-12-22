#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QQmlEngine>
#include <QTimer>
#include <QVariantMap>

// What the networks this PC is on have been called (Home, Work or Public),
// as the firewall last loaded them: prismos-settings' settings-firewall
// writes /run/prismos/firewall-state.json each time a network comes, goes or
// is given a name. Only Wi-Fi and cables count, not a phone's cable, this
// PC's own hotspot, a VPN or anything virtual.
class NetworkTrust : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    // Everything this PC is on is public, by choice or because nobody has
    // answered, so other devices can't be found. False with the firewall
    // off, and while a network gives this PC no address (NetworkAddress).
    Q_PROPERTY(bool isPublic READ isPublic NOTIFY changed)
    // A network nobody has called anything yet: {uuid, name, wifi}, or
    // empty.
    Q_PROPERTY(QVariantMap unanswered READ unanswered NOTIFY changed)
    // The firewall's file, for tests.
    Q_PROPERTY(QString path READ path WRITE setPath NOTIFY changed)

public:
    explicit NetworkTrust(QObject *parent = nullptr);

    bool isPublic() const { return m_public; }
    QVariantMap unanswered() const { return m_unanswered; }
    QString path() const { return m_path; }
    void setPath(const QString &path);

Q_SIGNALS:
    void changed();

private:
    void watch();
    void read();
    bool addressMissing() const;

    QString m_path;
    QFileSystemWatcher m_watcher;
    QTimer m_settle;
    bool m_public = false;
    QVariantMap m_unanswered;
};
