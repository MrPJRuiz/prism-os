#include "networktrust.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>

NetworkTrust::NetworkTrust(QObject *parent)
    : QObject(parent)
    , m_path(QStringLiteral("/run/prismos/firewall-state.json"))
{
    // The file is replaced rather than written to, so its folder is watched,
    // and read once the firewall's burst of changes there is over.
    m_settle.setSingleShot(true);
    m_settle.setInterval(150);
    connect(&m_settle, &QTimer::timeout, this, &NetworkTrust::read);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, &m_settle, qOverload<>(&QTimer::start));
    watch();
    read();
}

void NetworkTrust::setPath(const QString &path)
{
    if (m_path == path) {
        return;
    }
    m_path = path;
    watch();
    read();
    Q_EMIT changed();
}

void NetworkTrust::watch()
{
    if (!m_watcher.directories().isEmpty()) {
        m_watcher.removePaths(m_watcher.directories());
    }
    const QString dir = QFileInfo(m_path).absolutePath();
    if (QFileInfo::exists(dir)) {
        m_watcher.addPath(dir);
    }
}

// prismos-network's word, next to the firewall's file, that a network gives
// this PC no address. The same places say so, and that comes first: nothing
// would show up on such a network whatever it was called.
bool NetworkTrust::addressMissing() const
{
    QFile file(QFileInfo(m_path).absoluteDir().filePath(QStringLiteral("network-address.json")));
    return file.open(QIODevice::ReadOnly)
        && !QJsonDocument::fromJson(file.readAll()).object().value(QLatin1String("networks")).toArray().isEmpty();
}

void NetworkTrust::read()
{
    QFile file(m_path);
    QJsonArray networks;
    bool loaded = false;
    if (!addressMissing() && file.open(QIODevice::ReadOnly)) {
        const QJsonObject state = QJsonDocument::fromJson(file.readAll()).object();
        networks = state.value(QLatin1String("networks")).toArray();
        loaded = state.value(QLatin1String("loaded")).toBool();
    }
    bool anyPublic = false;
    bool anyOther = false;
    QVariantMap unanswered;
    for (const QJsonValue &value : std::as_const(networks)) {
        const QJsonObject network = value.toObject();
        const QString type = network.value(QLatin1String("type")).toString();
        const bool wifi = type == QLatin1String("802-11-wireless");
        if ((!wifi && type != QLatin1String("802-3-ethernet")) || network.value(QLatin1String("shared")).toBool()) {
            continue;
        }
        const QString trust = network.value(QLatin1String("trust")).toString();
        if (trust == QLatin1String("public") || trust == QLatin1String("unanswered")) {
            anyPublic = true;
        } else {
            anyOther = true;
        }
        if (unanswered.isEmpty() && network.value(QLatin1String("ask")).toBool()) {
            unanswered = {
                {QStringLiteral("uuid"), network.value(QLatin1String("uuid")).toString()},
                {QStringLiteral("name"), network.value(QLatin1String("name")).toString()},
                {QStringLiteral("wifi"), wifi},
            };
        }
    }
    const bool isPublic = loaded && anyPublic && !anyOther;
    if (isPublic != m_public || unanswered != m_unanswered) {
        m_public = isPublic;
        m_unanswered = unanswered;
        Q_EMIT changed();
    }
}
