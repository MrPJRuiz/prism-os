/*
    SPDX-FileCopyrightText: 2026 Wild OS Developers <dev@wildos.io>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "memory.h"

#include <QFile>
#include <QTemporaryDir>
#include <QTest>

using namespace PrismOS::NumLockMemory;

class NumLockMemoryTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void remembersAcrossWrites()
    {
        QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("state/prismos/numlock"));
        QCOMPARE(read(path), std::nullopt);
        QVERIFY(write(path, true));
        QCOMPARE(read(path), std::optional<bool>(true));
        QVERIFY(write(path, false));
        QCOMPARE(read(path), std::optional<bool>(false));
    }

    void ignoresAnythingElse()
    {
        QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("numlock"));
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write("1\n");
        file.close();
        QCOMPARE(read(path), std::nullopt);
    }

    void desktopsOnLaptopsOff()
    {
        QVERIFY(defaultFor(QStringLiteral("3\n")));
        QVERIFY(defaultFor(QStringLiteral("7")));
        QVERIFY(defaultFor(QStringLiteral("35")));
        QVERIFY(!defaultFor(QStringLiteral("9")));
        QVERIFY(!defaultFor(QStringLiteral("10\n")));
        QVERIFY(!defaultFor(QStringLiteral("31")));
        QVERIFY(!defaultFor(QStringLiteral("2")));
        QVERIFY(!defaultFor(QString()));
    }

    void onlyForAsItWas()
    {
        const QString desktop = QStringLiteral("3");
        QCOMPARE(atStart(On, false, desktop), std::nullopt);
        QCOMPARE(atStart(Off, true, desktop), std::nullopt);
        QCOMPARE(atStart(AsItWas, false, desktop), std::optional<bool>(false));
        QCOMPARE(atStart(AsItWas, true, QStringLiteral("10")), std::optional<bool>(true));
        QCOMPARE(atStart(AsItWas, std::nullopt, desktop), std::optional<bool>(true));
        QCOMPARE(atStart(AsItWas, std::nullopt, QStringLiteral("10")), std::optional<bool>(false));
    }
};

QTEST_GUILESS_MAIN(NumLockMemoryTest)
#include "numlockmemorytest.moc"
