#include "parts.h"

#include <QTest>

class PartsTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    // A desktop crash was offered as a Calendar report (#385): Calendar
    // carries the taskbar's logs and comes first in the list.
    void crashesGoToTheirOwnPart_data()
    {
        QTest::addColumn<QString>("program");
        QTest::addColumn<QString>("part");
        QTest::newRow("desktop") << QStringLiteral("plasmashell") << QStringLiteral("desktop");
        QTest::newRow("desktop by path") << QStringLiteral("/usr/bin/plasmashell") << QStringLiteral("desktop");
        QTest::newRow("window manager") << QStringLiteral("kwin_wayland") << QStringLiteral("desktop");
        QTest::newRow("mail") << QStringLiteral("prismos-mail") << QStringLiteral("mail");
        QTest::newRow("calendar") << QStringLiteral("prismos-calendar") << QStringLiteral("calendar");
        QTest::newRow("calendar service") << QStringLiteral("evolution-calendar-factory") << QStringLiteral("calendar");
        QTest::newRow("files") << QStringLiteral("prismos-files") << QStringLiteral("files");
        QTest::newRow("unknown") << QStringLiteral("someapp") << QStringLiteral("other");
    }

    void crashesGoToTheirOwnPart()
    {
        QFETCH(QString, program);
        QFETCH(QString, part);
        QCOMPARE(Parts::byProgram(program).id, part);
    }

    // Calendar reports still gather the taskbar's and Mail's logs.
    void calendarKeepsBorrowedLogs()
    {
        const QStringList programs = Parts::byId(QStringLiteral("calendar")).programs;
        QVERIFY(programs.contains(QStringLiteral("plasmashell")));
        QVERIFY(programs.contains(QStringLiteral("prismos-mail")));
    }
};

QTEST_GUILESS_MAIN(PartsTest)
#include "parts_test.moc"
