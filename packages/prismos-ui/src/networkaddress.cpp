#include "networkaddress.h"

#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>

NetworkAddress::NetworkAddress(QObject *parent)
    : QObject(parent)
    , m_path(QStringLiteral("/run/prismos/network-address.json"))
{
    // The file is replaced rather than written to, so its folder is
    // watched. Other services write there too, a few files at a time.
    m_settle.setSingleShot(true);
    m_settle.setInterval(150);
    connect(&m_settle, &QTimer::timeout, this, &NetworkAddress::read);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, &m_settle, qOverload<>(&QTimer::start));
    m_trying.setSingleShot(true);
    connect(&m_trying, &QTimer::timeout, this, &NetworkAddress::changed);
    watch();
    read();
}

void NetworkAddress::setPath(const QString &path)
{
    if (m_path == path) {
        return;
    }
    m_path = path;
    watch();
    read();
    Q_EMIT changed();
}

void NetworkAddress::watch()
{
    if (!m_watcher.directories().isEmpty()) {
        m_watcher.removePaths(m_watcher.directories());
    }
    const QString dir = QFileInfo(m_path).absolutePath();
    if (QFileInfo::exists(dir)) {
        m_watcher.addPath(dir);
    }
}

void NetworkAddress::read()
{
    QFile file(m_path);
    QVariantMap problem;
    if (file.open(QIODevice::ReadOnly)) {
        const QJsonArray networks = QJsonDocument::fromJson(file.readAll()).object().value(QLatin1String("networks")).toArray();
        problem = networks.at(0).toObject().toVariantMap();
    }
    if (problem == m_problem) {
        return;
    }
    if (problem.isEmpty() || problem.value(QStringLiteral("uuid")) != m_problem.value(QStringLiteral("uuid"))) {
        m_trying.stop();
    }
    m_problem = problem;
    Q_EMIT changed();
}

QString NetworkAddress::title() const
{
    return tr("This network isn't giving your PC an address");
}

QString NetworkAddress::text() const
{
    return m_problem.value(QStringLiteral("refused")).toBool()
        ? tr("The router may have run out of addresses to give out. Restart the router, or try again.")
        : tr("Nothing will load until it does. Restart the router, or try again.");
}

QString NetworkAddress::actionText() const
{
    return trying() ? tr("Trying again") : tr("Try again");
}

void NetworkAddress::retry()
{
    const QString uuid = m_problem.value(QStringLiteral("uuid")).toString();
    if (uuid.isEmpty() || trying()) {
        return;
    }
    // As the person's own session, which may connect without a password.
    QProcess::startDetached(QStringLiteral("nmcli"),
                            {QStringLiteral("-w"), QStringLiteral("0"), QStringLiteral("connection"), QStringLiteral("up"), QStringLiteral("uuid"), uuid,
                             QStringLiteral("ifname"), m_problem.value(QStringLiteral("device")).toString()});
    // As long as prismos-network gives a network before it says so.
    m_trying.start(m_problem.value(QStringLiteral("wifi")).toBool() ? 25000 : 40000);
    Q_EMIT changed();
}
