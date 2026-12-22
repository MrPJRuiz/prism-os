#include "networkaddress.h"

#include <QFile>
#include <QSaveFile>
#include <QTemporaryDir>
#include <QTest>

class NetworkAddressTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void followsTheFile()
    {
        QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("network-address.json"));
        const auto write = [&](const QByteArray &text) {
            QSaveFile file(path);
            QVERIFY(file.open(QIODevice::WriteOnly));
            file.write(text);
            QVERIFY(file.commit());
        };
        // Stands in for nmcli and notes what it was asked.
        QFile fake(dir.filePath(QStringLiteral("nmcli")));
        QVERIFY(fake.open(QIODevice::WriteOnly));
        fake.write("#!/bin/sh\necho \"$@\" >> " + QFile::encodeName(dir.filePath(QStringLiteral("asked"))) + "\n");
        fake.close();
        fake.setPermissions(QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
        qputenv("PATH", QFile::encodeName(dir.path()) + ':' + qgetenv("PATH"));

        NetworkAddress address;
        address.setPath(path);
        QVERIFY(!address.missing());
        address.retry();
        QVERIFY(!address.trying());

        write(R"({"networks":[{"uuid":"u-1","name":"Home","device":"wlan0","wifi":true,"refused":false,"episode":1}]})");
        QTRY_VERIFY(address.missing());
        const QString plain = address.text();
        QCOMPARE(address.actionText(), QStringLiteral("Try again"));

        write(R"({"networks":[{"uuid":"u-1","name":"Home","device":"wlan0","wifi":true,"refused":true,"episode":1}]})");
        QTRY_VERIFY(address.text() != plain);

        address.retry();
        QVERIFY(address.trying());
        QCOMPARE(address.actionText(), QStringLiteral("Trying again"));
        QFile asked(dir.filePath(QStringLiteral("asked")));
        QTRY_VERIFY(asked.exists() && asked.size() > 0);
        QVERIFY(asked.open(QIODevice::ReadOnly));
        QCOMPARE(asked.readAll(), QByteArray("-w 0 connection up uuid u-1 ifname wlan0\n"));

        write(R"({"networks":[]})");
        QTRY_VERIFY(!address.missing());
        QVERIFY(!address.trying());
    }
};

QTEST_GUILESS_MAIN(NetworkAddressTest)
#include "networkaddress_test.moc"
