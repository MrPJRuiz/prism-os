#include "crashtrace.h"

#include <QDateTime>
#include <QFile>
#include <QTemporaryDir>
#include <QTest>

namespace
{
QByteArray sample(const QByteArray &program, qint64 time)
{
    return "prismos-crash-trace\t1\nprogram\t" + program + "\npid\t83\nsignal\t11\ntime\t" + QByteArray::number(time)
        + "\n"
          "frame\t0\t" + program + "\t0x11c9\t_Z11readThroughP6Widget\t0x0\n"
          "frame\t1\t" + program + "\t0x12a6\n"
          "frame\t2\t/lib/x86_64-linux-gnu/libQt6Core.so.6\t0x1d5e17\t_ZN7QObject5eventEP6QEvent\t0x137\n"
          "module\t" + program + "\t3a96378ad30762a4492fe7e820e0953ddc8f63b1\n"
          "module\t/lib/x86_64-linux-gnu/libQt6Core.so.6\t94d9d631bd658383e9aa6c5526e73c2470b61dd1\n";
}

void save(const QString &path, const QByteArray &data)
{
    QFile file(path);
    QVERIFY(file.open(QIODevice::WriteOnly));
    file.write(data);
}
}

class CrashTraceTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void showsFunctionsByName()
    {
        QString program;
        QDateTime time;
        const QString text = CrashTrace::format(sample("/usr/bin/plasmashell", 1797801361), &program, &time);
        QCOMPARE(program, QStringLiteral("plasmashell"));
        QCOMPARE(time.toSecsSinceEpoch(), 1797801361);
        QVERIFY(text.contains(QStringLiteral("Where plasmashell stopped (SIGSEGV")));
        QVERIFY(text.contains(QStringLiteral("#0  readThrough(Widget*)+0x0 in plasmashell (0x11c9)")));
        QVERIFY(text.contains(QStringLiteral("#1  plasmashell+0x12a6")));
        QVERIFY(text.contains(QStringLiteral("QObject::event(QEvent*)+0x137 in libQt6Core.so.6")));
        QVERIFY(text.contains(QStringLiteral("/lib/x86_64-linux-gnu/libQt6Core.so.6 94d9d631bd658383e9aa6c5526e73c2470b61dd1")));
    }

    void ignoresOtherFiles()
    {
        QVERIFY(CrashTrace::format("hello\nworld\n").isEmpty());
        QVERIFY(CrashTrace::format(QByteArray()).isEmpty());
    }

    // Control characters in a library's name can't reshape the report.
    void keepsNamesOnOneLine()
    {
        const QString text = CrashTrace::format("prismos-crash-trace\t1\nprogram\t/usr/bin/x\x1b[2J\nsignal\t6\ntime\t1\nframe\t0\t/lib/a\rb.so\t0x1\n");
        QVERIFY(!text.contains(QChar(0x1b)));
        QVERIFY(!text.contains(QLatin1Char('\r')));
        QVERIFY(text.contains(QStringLiteral("SIGABRT")));
    }

    void picksThePartsCrashesInTheWindow()
    {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const qint64 now = QDateTime::currentSecsSinceEpoch();
        save(dir.filePath(QStringLiteral("a.trace")), sample("/usr/bin/plasmashell", now - 30));
        save(dir.filePath(QStringLiteral("b.trace")), sample("/usr/bin/prismos-files", now - 20));
        save(dir.filePath(QStringLiteral("c.trace")), sample("/usr/bin/plasmashell", now - 86400));
        save(dir.filePath(QStringLiteral("d.trace")), "not a trace");
        QFile::link(dir.filePath(QStringLiteral("a.trace")), dir.filePath(QStringLiteral("e.trace")));

        const QDateTime since = QDateTime::fromSecsSinceEpoch(now - 600);
        const QDateTime until = QDateTime::fromSecsSinceEpoch(now);
        QString program;
        QDateTime time;
        const QString desktop = CrashTrace::collect(dir.path(), since, until, Parts::byId(QStringLiteral("desktop")), &program, &time);
        QCOMPARE(desktop.count(QStringLiteral("Where plasmashell stopped")), 1);
        QVERIFY(!desktop.contains(QStringLiteral("prismos-files")));
        QCOMPARE(program, QStringLiteral("plasmashell"));

        // Calendar only borrows the desktop's logs, not its crashes.
        QString none;
        QVERIFY(CrashTrace::collect(dir.path(), since, until, Parts::byId(QStringLiteral("calendar")), &none, &time).isEmpty());

        const QString other = CrashTrace::collect(dir.path(), since, until, Parts::byId(QStringLiteral("other")), &program, &time);
        QVERIFY(other.contains(QStringLiteral("Where plasmashell stopped")));
        QVERIFY(other.contains(QStringLiteral("Where prismos-files stopped")));
    }
};

QTEST_GUILESS_MAIN(CrashTraceTest)
#include "crashtrace_test.moc"
