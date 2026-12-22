#include "addresswatch.h"

#include <algorithm>

namespace
{
// NMDeviceState
constexpr uint prepare = 40;
constexpr uint ipConfig = 70;
constexpr uint activated = 100;
}

void AddressWatch::see(const QString &device, const Look &look, qint64 now)
{
    auto it = m_entries.find(device);
    if (look.state < prepare || look.state > activated) {
        // Between attempts. NetworkManager lets a cable go when no address
        // comes and starts over, which is all one problem.
        if (it == m_entries.end()) {
            return;
        }
        if (it->idle == 0) {
            it->idle = now;
        }
        if (!it->shown || now - it->idle >= idleLimit) {
            m_entries.erase(it);
        }
        return;
    }
    if (it != m_entries.end() && !look.uuid.isEmpty() && it->problem.uuid != look.uuid) {
        m_entries.erase(it);
        it = m_entries.end();
    }
    if (!look.expected || look.served) {
        // An attempt has no address of its own until it asks for one.
        if (it != m_entries.end() && (look.state >= ipConfig || !look.expected)) {
            m_entries.erase(it);
        }
        return;
    }
    if (it != m_entries.end()) {
        it->idle = 0;
    }
    if (look.state < ipConfig) {
        return;
    }
    if (it == m_entries.end()) {
        Entry entry;
        entry.problem = {device, look.uuid, look.name, look.wifi, false, 0};
        entry.since = now;
        it = m_entries.insert(device, entry);
    }
    it->problem.name = look.name;
    const qint64 wait = it->problem.refused ? refusedWait : look.wifi ? wifiWait : wiredWait;
    if (!it->shown && now - it->since >= wait) {
        it->shown = true;
        it->problem.episode = ++m_episode;
    }
}

void AddressWatch::stopped(const QString &device)
{
    m_entries.remove(device);
}

qint64 AddressWatch::waitingSince(const QString &device) const
{
    const auto it = m_entries.constFind(device);
    return it == m_entries.cend() || it->shown ? 0 : it->since;
}

void AddressWatch::setRefused(const QString &device, bool refused)
{
    const auto it = m_entries.find(device);
    if (it != m_entries.end()) {
        it->problem.refused = refused;
    }
}

QList<AddressWatch::Problem> AddressWatch::problems() const
{
    QList<Problem> list;
    for (const Entry &entry : m_entries) {
        if (entry.shown) {
            list.append(entry.problem);
        }
    }
    std::sort(list.begin(), list.end(), [](const Problem &a, const Problem &b) { return a.episode < b.episode; });
    return list;
}

// "no lease" while an attempt runs is the router's DHCPNAK. NetworkManager
// writes the same line as it cancels one, and starts a last transaction in
// between, so only an attempt that began with ip-config counts.
bool AddressWatch::refusedInLog(const QString &log, const QString &interface)
{
    const QString dhcp = QStringLiteral("dhcp4 (%1): ").arg(interface);
    const QString device = QStringLiteral("device (%1): state change: ").arg(interface);
    bool running = false;
    bool refused = false;
    for (const QString &line : log.split(QLatin1Char('\n'))) {
        if (line.contains(device)) {
            if (line.contains(QLatin1String("-> ip-config "))) {
                running = true;
                refused = false;
            }
        } else if (const qsizetype at = line.indexOf(dhcp); at >= 0) {
            const QStringView what = QStringView(line).mid(at + dhcp.size());
            if (what.startsWith(QLatin1String("canceled"))) {
                running = false;
            } else if (running && what.startsWith(QLatin1String("state changed no lease"))) {
                refused = true;
            } else if (what.startsWith(QLatin1String("state changed new lease"))) {
                refused = false;
            }
        }
    }
    return refused;
}

bool AddressWatch::stillTrying(uint reason)
{
    switch (reason) {
    case 0: // none
    case 4: // the IP settings could not be used
    case 5: // no address
    case 15: // DHCP did not start
    case 16: // DHCP error
    case 17: // DHCP failed
    case 60: // a new activation, such as Try again
        return true;
    default:
        return false;
    }
}
