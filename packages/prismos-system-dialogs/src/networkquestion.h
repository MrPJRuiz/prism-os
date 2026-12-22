#pragma once

#include <QElapsedTimer>
#include <QFileSystemWatcher>
#include <QHash>
#include <QObject>
#include <QSet>
#include <QTimer>

#include <functional>

// When to ask "Is this your home, work or a public network?".
//
// The firewall (prismos-settings' settings-firewall) lists the networks this
// PC is on in /run/prismos/firewall-state.json and marks the ones somebody
// should be asked about: Wi-Fi and cables nobody has chosen for, never a
// VPN, a phone's cable or anything virtual. Each is asked about once per
// session, once it has been up for a moment and nothing is in the way: a
// network giving this PC no address, which has its own notice
// (network-address.json, from prismos-network), a sign-in page the network
// wants first, a game or a film, the lock screen,
// the welcome screens or another prompt. If the network goes, or is
// answered for in Settings, the question goes with it.
class NetworkQuestion : public QObject
{
    Q_OBJECT

public:
    struct Hooks {
        // Nothing is in the way of asking now, given how long the network
        // has been waiting for its question, in milliseconds.
        std::function<bool(qint64 waited)> clear;
        std::function<void(const QString &uuid, const QString &name)> ask;
        std::function<void()> cancel;
    };

    // askedFile remembers this session's answers if the service restarts.
    NetworkQuestion(const QString &stateFile, const QString &askedFile, Hooks hooks, QObject *parent = nullptr);

    // The first question waits for the desktop to come up.
    void start(int firstDelayMs = 15000);
    // How long a network is up before it is asked about, which gives
    // NetworkManager time to notice a sign-in page.
    // On a network with IPv6 alone prismos-network can take most of a minute
    // to tell whether it works or has a router that gives out no IPv4
    // address, and that notice comes first.
    void setSettle(int ms, int ipv6Ms = 60000)
    {
        m_settle = ms;
        m_settleIpv6 = ipv6Ms;
    }

    // The live USB is never asked: nothing it is told is kept.
    static bool liveSession();
    // The network wants signing in to on a page of its own first.
    static bool signInPage();

public Q_SLOTS:
    // Answered, or closed by the person: not again this session.
    void settled(const QString &uuid);
    // The question came off the screen some other way, such as a battery
    // warning taking its place; it is asked again when that has gone.
    void dropped();
    void check();

private:
    bool addressMissing() const;

    QString m_stateFile;
    QString m_askedFile;
    Hooks m_hooks;
    QFileSystemWatcher m_watcher;
    QTimer m_retry;
    QTimer m_changed;
    int m_settle = 5000;
    int m_settleIpv6 = 60000;
    bool m_started = false;
    QString m_showing;
    QSet<QString> m_asked;
    QHash<QString, QElapsedTimer> m_since;
};
