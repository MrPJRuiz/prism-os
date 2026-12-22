#include "networkquestion.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDBusVariant>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>

#include <algorithm>

NetworkQuestion::NetworkQuestion(const QString &stateFile, const QString &askedFile, Hooks hooks, QObject *parent)
    : QObject(parent)
    , m_stateFile(stateFile)
    , m_askedFile(askedFile)
    , m_hooks(std::move(hooks))
{
    QFile file(m_askedFile);
    if (file.open(QIODevice::ReadOnly)) {
        for (const QByteArray &line : file.readAll().split('\n')) {
            if (!line.trimmed().isEmpty()) {
                m_asked.insert(QString::fromUtf8(line.trimmed()));
            }
        }
    }
    // Only runs while a question is waiting for its moment.
    m_retry.setInterval(5000);
    connect(&m_retry, &QTimer::timeout, this, &NetworkQuestion::check);
    m_changed.setSingleShot(true);
    m_changed.setInterval(200);
    connect(&m_changed, &QTimer::timeout, this, &NetworkQuestion::check);
    // The file is replaced each time, so its folder is watched.
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, &m_changed, qOverload<>(&QTimer::start));
}

void NetworkQuestion::start(int firstDelayMs)
{
    QTimer::singleShot(firstDelayMs, this, [this] {
        m_started = true;
        m_watcher.addPath(QFileInfo(m_stateFile).absolutePath());
        check();
    });
}

bool NetworkQuestion::addressMissing() const
{
    QFile file(QFileInfo(m_stateFile).absoluteDir().filePath(QStringLiteral("network-address.json")));
    return file.open(QIODevice::ReadOnly)
        && !QJsonDocument::fromJson(file.readAll()).object().value(QLatin1String("networks")).toArray().isEmpty();
}

void NetworkQuestion::check()
{
    if (!m_started) {
        return;
    }
    QFile file(m_stateFile);
    QJsonArray networks;
    if (!addressMissing() && file.open(QIODevice::ReadOnly)) {
        networks = QJsonDocument::fromJson(file.readAll()).object().value(QLatin1String("networks")).toArray();
    }
    QStringList open;
    QHash<QString, QString> names;
    QHash<QString, int> settle;
    for (const QJsonValue &value : std::as_const(networks)) {
        const QJsonObject network = value.toObject();
        const QString uuid = network.value(QLatin1String("uuid")).toString();
        if (network.value(QLatin1String("ask")).toBool() && !uuid.isEmpty()) {
            open.append(uuid);
            names.insert(uuid, network.value(QLatin1String("name")).toString());
            const QJsonArray v4 = network.value(QLatin1String("v4")).toArray();
            const bool given = std::any_of(v4.begin(), v4.end(), [](const QJsonValue &range) { return !range.toString().startsWith(QLatin1String("169.254.")); });
            settle.insert(uuid, given ? m_settle : m_settleIpv6);
        }
    }
    m_since.removeIf([&](const auto &it) { return !open.contains(it.key()); });
    for (const QString &uuid : std::as_const(open)) {
        if (!m_since.contains(uuid)) {
            m_since[uuid].start();
        }
    }

    if (!m_showing.isEmpty()) {
        if (open.contains(m_showing)) {
            return;
        }
        m_showing.clear();
        m_hooks.cancel();
    }
    open.removeIf([this](const QString &uuid) { return m_asked.contains(uuid); });
    if (open.isEmpty()) {
        m_retry.stop();
        return;
    }
    if (!m_retry.isActive()) {
        m_retry.start();
    }
    for (const QString &uuid : std::as_const(open)) {
        const qint64 waited = m_since.value(uuid).elapsed();
        if (waited >= settle.value(uuid) && m_hooks.clear(waited)) {
            m_retry.stop();
            m_showing = uuid;
            m_hooks.ask(uuid, names.value(uuid));
            return;
        }
    }
}

void NetworkQuestion::settled(const QString &uuid)
{
    if (m_showing == uuid) {
        m_showing.clear();
    }
    if (!m_asked.contains(uuid)) {
        m_asked.insert(uuid);
        QFile file(m_askedFile);
        if (file.open(QIODevice::Append)) {
            file.write(uuid.toUtf8() + '\n');
        }
    }
    m_changed.start();
}

void NetworkQuestion::dropped()
{
    if (!m_showing.isEmpty()) {
        m_showing.clear();
        m_retry.start();
    }
}

bool NetworkQuestion::liveSession()
{
    QFile file(QStringLiteral("/proc/cmdline"));
    const QByteArray cmdline = file.open(QIODevice::ReadOnly) ? file.readAll() : QByteArray();
    return cmdline.contains("boot=live") || cmdline.contains("rd.live.image") || QFileInfo::exists(QStringLiteral("/run/initramfs/live"))
        || QFileInfo::exists(QStringLiteral("/run/live/medium"));
}

bool NetworkQuestion::signInPage()
{
    auto get = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.NetworkManager"), QStringLiteral("/org/freedesktop/NetworkManager"),
                                              QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"));
    get << QStringLiteral("org.freedesktop.NetworkManager") << QStringLiteral("Connectivity");
    const QDBusReply<QDBusVariant> reply = QDBusConnection::systemBus().call(get, QDBus::Block, 1500);
    // NM_CONNECTIVITY_PORTAL
    return reply.isValid() && reply.value().variant().toUInt() == 2;
}
