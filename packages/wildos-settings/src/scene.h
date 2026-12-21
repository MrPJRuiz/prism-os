#pragma once
#include <QDateTime>
#include <QSettings>

// Keep in sync with the wallpaper's PrismScene.js. Never turn arbitrary
// schedule values into file paths.
inline QString prismScene(const QDateTime &now = QDateTime::currentDateTime())
{
    QSettings schedule(QStringLiteral("/run/prism-idle/sun.ini"), QSettings::IniFormat);
    if (schedule.value(QStringLiteral("expires")).toLongLong() > now.toMSecsSinceEpoch()) {
        const auto events = schedule.value(QStringLiteral("events")).toString().split(QLatin1Char(' '));
        for (auto it = events.crbegin(); it != events.crend(); ++it) {
            const QString scene = it->section(QLatin1Char(':'), 1, 1);
            if (it->section(QLatin1Char(':'), 0, 0).toLongLong() <= now.toMSecsSinceEpoch()
                && (scene == QLatin1String("dawn") || scene == QLatin1String("day")
                    || scene == QLatin1String("sunset") || scene == QLatin1String("night")))
                return scene;
        }
    }
    const int minutes = now.time().hour() * 60 + now.time().minute();
    if (minutes < 375 || minutes >= 1185) return QStringLiteral("night");
    if (minutes < 465) return QStringLiteral("dawn");
    return minutes < 1095 ? QStringLiteral("day") : QStringLiteral("sunset");
}
