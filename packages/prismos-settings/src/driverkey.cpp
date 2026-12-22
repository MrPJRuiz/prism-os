#include "driverkey.h"

#include <QFile>

namespace
{
QString readFile(const char *name)
{
    QFile file(QStringLiteral("/var/lib/prismos/graphics-driver/") + QLatin1String(name));
    return file.open(QIODevice::ReadOnly) ? QString::fromLatin1(file.read(64)).trimmed() : QString();
}
}

DriverKey::DriverKey(QObject *parent)
    : QObject(parent)
{
    refresh();
}

void DriverKey::refresh()
{
    const QString code = readFile("enrol-code");
    const QString last = readFile("enrol-result");
    const QString result = last.section(QLatin1Char(' '), 0, 0);
    const int tries = last.section(QLatin1Char(' '), 1, 1).toInt();
    if (code != m_code || result != m_result || tries != m_tries) {
        m_code = code;
        m_result = result;
        m_tries = tries;
        Q_EMIT changed();
    }
}
