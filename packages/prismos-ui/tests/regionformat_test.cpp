#include "regionformat.h"
#include "regionlocale.h"
#include "timeformat.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <QDBusConnection>
#include <QSignalSpy>
#include <QStandardPaths>
#include <QTest>

class RegionFormatTest : public QObject
{
    Q_OBJECT

private:
    // As Settings writes it, then as the watcher would pass it on.
    static void write(const char *key, const QString &value, KConfig::WriteConfigFlags flags = KConfig::Normal)
    {
        auto config = KSharedConfig::openConfig(QStringLiteral("plasma-localerc"), KConfig::NoGlobals);
        KConfigGroup formats(config, QStringLiteral("Formats"));
        if (value.isEmpty()) {
            formats.deleteEntry(key);
        } else {
            formats.writeEntry(key, value, flags);
        }
        config->sync();
    }

private Q_SLOTS:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        qunsetenv("LC_ALL");
        qunsetenv("LC_TIME");
        qunsetenv("LC_NUMERIC");
        qunsetenv("LC_MEASUREMENT");
        qputenv("LANG", "en_GB.UTF-8");
    }

    // RegionFormat passes a change on to this process's environment, so
    // each test starts from the session's own again.
    void init()
    {
        for (const char *key : {"LANG", "LC_TIME", "LC_NUMERIC", "LC_MONETARY", "LC_MEASUREMENT", "LC_PAPER"}) {
            write(key, {});
            qunsetenv(key);
        }
        qputenv("LANG", "en_GB.UTF-8");
    }

    void names()
    {
        QCOMPARE(RegionLocale::name(QStringLiteral("en_US.UTF-8")), QStringLiteral("en_US"));
        QCOMPARE(RegionLocale::name(QStringLiteral("de_DE.utf8@euro")), QStringLiteral("de_DE"));
        QCOMPARE(RegionLocale::name(QStringLiteral(" vi_VN ")), QStringLiteral("vi_VN"));
        QCOMPARE(RegionLocale::name(QStringLiteral("POSIX")), QStringLiteral("C"));
        QCOMPARE(RegionLocale::name(QString()), QString());
    }

    void systems_data()
    {
        QTest::addColumn<QString>("locale");
        QTest::addColumn<int>("system");
        QTest::newRow("US") << QStringLiteral("en_US.UTF-8") << int(QLocale::ImperialUSSystem);
        QTest::newRow("UK") << QStringLiteral("en_GB.UTF-8") << int(QLocale::ImperialUKSystem);
        QTest::newRow("Germany") << QStringLiteral("de_DE.UTF-8") << int(QLocale::MetricSystem);
        QTest::newRow("C") << QStringLiteral("C.UTF-8") << int(QLocale::MetricSystem);
        QTest::newRow("empty") << QString() << int(QLocale::MetricSystem);
    }

    void systems()
    {
        QFETCH(QString, locale);
        QFETCH(int, system);
        QCOMPARE(int(RegionLocale::systemFor(locale)), system);
    }

    void ranking()
    {
        const QString us = QStringLiteral("en_US.UTF-8");
        const QString uk = QStringLiteral("en_GB.UTF-8");
        QCOMPARE(RegionLocale::pick(us, uk, uk, uk, uk), QStringLiteral("en_US"));
        // Settings' choice wins over the one this session started with.
        QCOMPARE(RegionLocale::pick({}, us, uk, uk, uk), QStringLiteral("en_US"));
        QCOMPARE(RegionLocale::pick({}, {}, us, uk, uk), QStringLiteral("en_US"));
        QCOMPARE(RegionLocale::pick({}, {}, {}, us, uk), QStringLiteral("en_US"));
        QCOMPARE(RegionLocale::pick({}, QStringLiteral(" "), {}, {}, us), QStringLiteral("en_US"));
        QCOMPARE(RegionLocale::pick({}, {}, {}, {}, {}), QString());
    }

    // The reporter's two cases: UK English with US measurements, and UK
    // English with the US short date.
    void followsSettings()
    {
        write("LANG", QStringLiteral("en_GB.UTF-8"));
        RegionFormat region;
        QCOMPARE(region.time(), QStringLiteral("en_GB"));
        QVERIFY(!region.fahrenheit());
        QCOMPARE(QLocale(region.time()).dateFormat(QLocale::ShortFormat), QStringLiteral("dd/MM/yyyy"));

        QSignalSpy spy(&region, &RegionFormat::changed);
        write("LC_MEASUREMENT", QStringLiteral("en_US.UTF-8"));
        write("LC_TIME", QStringLiteral("en_US.UTF-8"));
        // What the watcher does when Settings writes.
        region.read();
        QCOMPARE(spy.count(), 1);
        QVERIFY(region.fahrenheit());
        QCOMPARE(region.measurement(), QStringLiteral("en_US"));
        QCOMPARE(QLocale(region.time()).dateFormat(QLocale::ShortFormat), QStringLiteral("M/d/yy"));
        QCOMPARE(region.numeric(), QStringLiteral("en_GB"));

        write("LC_MEASUREMENT", QStringLiteral("de_DE.UTF-8"));
        QVERIFY(!RegionFormat().fahrenheit());

        // What Settings chose reaches programs started from here.
        QCOMPARE(qEnvironmentVariable("LC_TIME"), QStringLiteral("en_US.UTF-8"));

        // Nothing in Settings: the session's own variables, LC_ before LANG.
        init();
        qputenv("LC_MEASUREMENT", "en_US.UTF-8");
        QVERIFY(RegionFormat().fahrenheit());
        qunsetenv("LC_MEASUREMENT");
        QVERIFY(!RegionFormat().fahrenheit());
    }

    // Settings' change reaches a running taskbar without signing out.
    void watcherHearsSettings()
    {
        if (!QDBusConnection::sessionBus().isConnected()) {
            QSKIP("needs a session bus, as KConfigWatcher does");
        }
        write("LANG", QStringLiteral("en_GB.UTF-8"));
        RegionFormat region;
        TimeFormat clock;
        QVERIFY(!region.fahrenheit());
        QCOMPARE(clock.shortFormat(), QStringLiteral("HH:mm"));
        write("LC_MEASUREMENT", QStringLiteral("en_US.UTF-8"), KConfig::Notify);
        write("LC_TIME", QStringLiteral("en_US.UTF-8"), KConfig::Notify);
        QTRY_VERIFY(region.fahrenheit());
        QTRY_COMPARE(region.time(), QStringLiteral("en_US"));
        QTRY_VERIFY(clock.shortFormat().contains(QLatin1Char('a'), Qt::CaseInsensitive));
    }

    void paperAndEnvironment()
    {
        write("LANG", QStringLiteral("en_GB.UTF-8"));
        write("LC_PAPER", QStringLiteral("en_GB.UTF-8"));
        QVERIFY(!RegionLocale::letterPaper());
        write("LC_PAPER", QStringLiteral("fr_CA.UTF-8"));
        QVERIFY(RegionLocale::letterPaper());
        write("LC_PAPER", QStringLiteral("en_US.UTF-8"));
        QVERIFY(RegionLocale::letterPaper());

        // A program started from here gets what Settings chose.
        write("LC_TIME", QStringLiteral("en_US.UTF-8"));
        qputenv("LC_TIME", "en_GB.UTF-8");
        RegionLocale::applyToEnvironment();
        QCOMPARE(qEnvironmentVariable("LC_TIME"), QStringLiteral("en_US.UTF-8"));
        QCOMPARE(qEnvironmentVariable("LC_PAPER"), QStringLiteral("en_US.UTF-8"));
        qunsetenv("LC_TIME");
        qunsetenv("LC_PAPER");
        qputenv("LANG", "en_GB.UTF-8");

        qputenv("LC_ALL", "de_DE.UTF-8");
        QCOMPARE(RegionLocale::category(QStringLiteral("LC_TIME")), QStringLiteral("de_DE"));
        RegionLocale::applyToEnvironment();
        QVERIFY(qEnvironmentVariableIsEmpty("LC_TIME"));
        qunsetenv("LC_ALL");
    }

    void timeFormatFollowsRegion()
    {
        write("LANG", QStringLiteral("en_GB.UTF-8"));
        QCOMPARE(TimeFormat().shortFormat(), QStringLiteral("HH:mm"));
        write("LC_TIME", QStringLiteral("en_US.UTF-8"));
        QVERIFY(TimeFormat().shortFormat().contains(QLatin1Char('a'), Qt::CaseInsensitive));
    }

    void longDateParts_data()
    {
        QTest::addColumn<QString>("region");
        QTest::addColumn<QString>("weekdayAndDay");
        QTest::addColumn<QString>("dayMonthYear");
        QTest::addColumn<QString>("dayAndMonth");
        QTest::addColumn<QString>("monthAndYear");
        const auto row = [](const char *region, const char *a, const char *b, const char *c, const char *d) {
            QTest::newRow(region) << QString::fromUtf8(region) << QString::fromUtf8(a) << QString::fromUtf8(b) << QString::fromUtf8(c) << QString::fromUtf8(d);
        };
        row("en_GB", "Tuesday 22 December", "22 December 2026", "22 December", "December 2026");
        row("en_US", "Tuesday, December 22", "December 22, 2026", "December 22", "December 2026");
        row("es_ES", "martes, 22 de diciembre", "22 de diciembre de 2026", "22 de diciembre", "diciembre de 2026");
        row("da_DK", "tirsdag den 22. december", "22. december 2026", "22. december", "december 2026");
        row("ru_RU", "вторник 22 декабря", "22 декабря 2026 г.", "22 декабря", "декабря 2026 г.");
        row("lt_LT", "gruodžio 22 d., antradienis", "2026 m. gruodžio 22 d.", "gruodžio 22 d.", "2026 m. gruodžio");
        row("ja_JP", "12月22日火曜日", "2026年12月22日", "12月22日", "2026年12月");
        row("ko_KR", "12월 22일 화요일", "2026년 12월 22일", "12월 22일", "2026년 12월");
    }

    void longDateParts()
    {
        QFETCH(QString, region);
        write("LC_TIME", region + QStringLiteral(".UTF-8"));
        const RegionFormat format;
        const QDate day(2026, 12, 22);
        // CLDR uses narrow and no-break spaces here and there.
        const auto text = [&](const QString &pattern) { return QLocale(region).toString(day, pattern).simplified().replace(QChar(0x202f), QLatin1Char(' ')); };
        QTEST(text(format.weekdayAndDay()), "weekdayAndDay");
        QTEST(text(format.dayMonthYear()), "dayMonthYear");
        QTEST(text(format.dayAndMonth()), "dayAndMonth");
        QTEST(text(format.monthAndYear()), "monthAndYear");
    }
};

QTEST_GUILESS_MAIN(RegionFormatTest)
#include "regionformat_test.moc"
