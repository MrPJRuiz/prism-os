#include "dropmenu.h"

#include <QFile>
#include <QTemporaryDir>
#include <QTest>

#include <unistd.h>

// What a drag with the right button offers where it ends.
class DropMenuTest : public QObject
{
    Q_OBJECT

    QTemporaryDir m_dir;
    QUrl at(const QString &name) const { return QUrl::fromLocalFile(m_dir.filePath(name)); }

    void check(const QVariantMap &can, bool copy, bool move, bool link, const QString &preferred)
    {
        QCOMPARE(can.value(QStringLiteral("copy")).toBool(), copy);
        QCOMPARE(can.value(QStringLiteral("move")).toBool(), move);
        QCOMPARE(can.value(QStringLiteral("link")).toBool(), link);
        QCOMPARE(can.value(QStringLiteral("preferred")).toString(), preferred);
    }

private Q_SLOTS:
    void initTestCase()
    {
        QDir dir(m_dir.path());
        QVERIFY(dir.mkpath(QStringLiteral("a/inner")) && dir.mkpath(QStringLiteral("b")) && dir.mkpath(QStringLiteral("locked")));
        for (const char *name : {"a/one", "a/two", "locked/kept"}) {
            QFile file(m_dir.filePath(QLatin1String(name)));
            QVERIFY(file.open(QIODevice::WriteOnly));
        }
        QVERIFY(QFile::setPermissions(m_dir.filePath(QStringLiteral("locked")), QFile::ReadOwner | QFile::ExeOwner));
    }

    void cleanupTestCase()
    {
        QFile::setPermissions(m_dir.filePath(QStringLiteral("locked")), QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    }

    void files()
    {
        const QList<QUrl> urls = {at(QStringLiteral("a/one")), at(QStringLiteral("a/two"))};
        check(DropMenu::choices(urls, at(QStringLiteral("b")), true), true, true, true, QStringLiteral("move"));
        check(DropMenu::choices(urls, at(QStringLiteral("b")), false), true, true, true, QStringLiteral("copy"));
    }

    void readOnlySourcesStay()
    {
        if (geteuid() == 0) {
            QSKIP("root can write everywhere");
        }
        const QUrl kept = at(QStringLiteral("locked/kept"));
        check(DropMenu::choices({kept}, at(QStringLiteral("b")), true), true, false, true, QStringLiteral("copy"));
        // One of them is enough.
        check(DropMenu::choices({at(QStringLiteral("a/one")), kept}, at(QStringLiteral("b")), true), true, false, true, QStringLiteral("copy"));
        check(DropMenu::choices({QUrl(QStringLiteral("https://example.com/a.zip"))}, at(QStringLiteral("b")), true), true, false, true, QStringLiteral("copy"));
        QVERIFY(!DropMenu::canLeave(QUrl(QStringLiteral("file:///"))));
    }

    void folderIntoItself()
    {
        const QList<QUrl> urls = {at(QStringLiteral("a"))};
        check(DropMenu::choices(urls, QUrl(at(QStringLiteral("a")).toString() + QLatin1Char('/')), true), false, false, true, QString());
        check(DropMenu::choices(urls, at(QStringLiteral("a/inner")), true), false, false, true, QString());
        // Something else with it can still go.
        check(DropMenu::choices({at(QStringLiteral("a/inner")), at(QStringLiteral("a/one"))}, at(QStringLiteral("a/inner")), true), true, true, true, QStringLiteral("move"));
    }

    void recycleBin()
    {
        const QUrl bin(QStringLiteral("trash:/"));
        const QVariantMap into = DropMenu::choices({at(QStringLiteral("a/one"))}, bin, true);
        check(into, false, true, false, QStringLiteral("move"));
        QVERIFY(into.value(QStringLiteral("bin")).toBool());
        QVERIFY(!DropMenu::choices({QUrl(QStringLiteral("trash:/0-one"))}, at(QStringLiteral("b")), true).value(QStringLiteral("link")).toBool());
    }

    void nothing()
    {
        check(DropMenu::choices({}, at(QStringLiteral("b")), true), false, false, false, QString());
    }
};

QTEST_GUILESS_MAIN(DropMenuTest)
#include "dropmenu_test.moc"
