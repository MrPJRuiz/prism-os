#pragma once

#include <KConfigWatcher>

#include <QObject>
#include <QQmlEngine>
#include <QString>

// The regional formats chosen in Settings > Time and language > Language and
// region, part by part, for every Prism OS date, time, number and reading
// drawn in QML. Qt.locale() takes them from the environment the session got
// at sign-in, so a change in Settings reached the taskbar clock and the
// Weather only after signing out and back in. These follow it as it
// changes (regionlocale.h holds the rules, shared with the C++ apps):
//
//     Qt.locale(UI.RegionFormat.time).dateFormat(Locale.ShortFormat)
//
// Each part is a locale name such as "en_US", ready for Qt.locale().
class RegionFormat : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // Dates, times and the first day of the week (LC_TIME).
    Q_PROPERTY(QString time READ time NOTIFY changed)
    // The regional long date, and the same with parts left out, ready for
    // toString(): "Monday 9 November 2026", "Monday 9 November",
    // "9 November 2026", "9 November" and "November 2026" in the UK.
    Q_PROPERTY(QString longDate READ longDate NOTIFY changed)
    Q_PROPERTY(QString weekdayAndDay READ weekdayAndDay NOTIFY changed)
    Q_PROPERTY(QString dayMonthYear READ dayMonthYear NOTIFY changed)
    Q_PROPERTY(QString dayAndMonth READ dayAndMonth NOTIFY changed)
    Q_PROPERTY(QString monthAndYear READ monthAndYear NOTIFY changed)
    // Decimal point and thousands separator (LC_NUMERIC).
    Q_PROPERTY(QString numeric READ numeric NOTIFY changed)
    // Currency symbol and where it goes (LC_MONETARY).
    Q_PROPERTY(QString monetary READ monetary NOTIFY changed)
    // Metric or imperial (LC_MEASUREMENT).
    Q_PROPERTY(QString measurement READ measurement NOTIFY changed)
    // Temperatures in Fahrenheit: the US measurement system only. The UK's
    // imperial system keeps Celsius, as UK forecasts do.
    Q_PROPERTY(bool fahrenheit READ fahrenheit NOTIFY changed)

public:
    explicit RegionFormat(QObject *parent = nullptr);

    QString time() const { return m_time; }
    QString longDate() const;
    QString weekdayAndDay() const;
    QString dayMonthYear() const;
    QString dayAndMonth() const;
    QString monthAndYear() const;
    QString numeric() const { return m_numeric; }
    QString monetary() const { return m_monetary; }
    QString measurement() const { return m_measurement; }
    bool fahrenheit() const;

Q_SIGNALS:
    void changed();

private:
    friend class RegionFormatTest;
    void read();

    KConfigWatcher::Ptr m_watcher;
    QString m_time;
    QString m_numeric;
    QString m_monetary;
    QString m_measurement;
};
