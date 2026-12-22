#include "networkquestion.h"

#include <QFile>
#include <QSaveFile>
#include <QTemporaryDir>
#include <QTest>

// When a network is asked about, with the firewall's file made by hand.
class NetworkQuestionTest : public QObject
{
    Q_OBJECT

    struct Net {
        QString uuid;
        bool ask = true;
        QString v4 = QStringLiteral("192.168.1.0/24");
    };

    std::unique_ptr<QTemporaryDir> m_dir;
    QStringList m_shown;
    int m_cancelled = 0;
    bool m_clear = true;

    QString state() const { return m_dir->filePath(QStringLiteral("run/state.json")); }

    void write(const QList<Net> &nets)
    {
        QStringList items;
        for (const Net &net : nets) {
            items << QStringLiteral("{\"uuid\": \"%1\", \"name\": \"Net %1\", \"ask\": %2, \"v4\": [\"%3\"]}")
                         .arg(net.uuid, net.ask ? QStringLiteral("true") : QStringLiteral("false"), net.v4);
        }
        QSaveFile file(state());
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(QStringLiteral("{\"networks\": [%1]}").arg(items.join(QLatin1Char(','))).toUtf8());
        QVERIFY(file.commit());
    }

    std::unique_ptr<NetworkQuestion> make()
    {
        auto question = std::make_unique<NetworkQuestion>(state(), m_dir->filePath(QStringLiteral("asked")),
                                                          NetworkQuestion::Hooks{[this](qint64) { return m_clear; },
                                                                                 [this](const QString &uuid, const QString &) { m_shown << uuid; },
                                                                                 [this] { ++m_cancelled; }});
        question->setSettle(0);
        question->start(0);
        return question;
    }

private Q_SLOTS:
    void init()
    {
        m_dir = std::make_unique<QTemporaryDir>();
        QVERIFY(QDir(m_dir->path()).mkpath(QStringLiteral("run")));
        m_shown.clear();
        m_cancelled = 0;
        m_clear = true;
    }

    void asksOncePerSession()
    {
        write({{QStringLiteral("a")}});
        auto question = make();
        QTRY_COMPARE(m_shown, QStringList{QStringLiteral("a")});
        question->settled(QStringLiteral("a"));
        write({});
        QTest::qWait(400);
        write({{QStringLiteral("a")}});
        QTest::qWait(500);
        QCOMPARE(m_shown.size(), 1);
        // The service restarting in the same session does not ask again.
        question.reset();
        question = make();
        QTest::qWait(500);
        QCOMPARE(m_shown.size(), 1);
    }

    void alreadyChosenIsNotAsked()
    {
        write({{QStringLiteral("a"), false}});
        const auto question = make();
        QTest::qWait(500);
        QVERIFY(m_shown.isEmpty());
    }

    void waitsUntilNothingIsInTheWay()
    {
        m_clear = false;
        write({{QStringLiteral("a")}});
        const auto question = make();
        QTest::qWait(500);
        QVERIFY(m_shown.isEmpty());
        m_clear = true;
        question->check();
        QCOMPARE(m_shown, QStringList{QStringLiteral("a")});
    }

    void waitsForTheNetworkToSettle()
    {
        write({{QStringLiteral("a")}});
        const auto question = make();
        question->setSettle(60000);
        QTest::qWait(400);
        QVERIFY(m_shown.isEmpty());
    }

    void ipv6AloneWaitsLonger()
    {
        write({{QStringLiteral("a"), true, QStringLiteral("169.254.0.0/16")}});
        const auto question = make();
        QTest::qWait(500);
        QVERIFY(m_shown.isEmpty());
        question->setSettle(0, 0);
        question->check();
        QCOMPARE(m_shown.size(), 1);
    }

    void goesWithTheNetwork()
    {
        write({{QStringLiteral("a")}});
        const auto question = make();
        QTRY_COMPARE(m_shown.size(), 1);
        write({});
        QTRY_COMPARE(m_cancelled, 1);
        // Never answered, so it is asked when the network is back.
        write({{QStringLiteral("a")}});
        QTRY_COMPARE(m_shown.size(), 2);
    }

    void goesWhenAnsweredInSettings()
    {
        write({{QStringLiteral("a")}});
        const auto question = make();
        QTRY_COMPARE(m_shown.size(), 1);
        write({{QStringLiteral("a"), false}});
        QTRY_COMPARE(m_cancelled, 1);
    }

    void noAddressComesFirst()
    {
        const auto address = [this](const char *networks) {
            QSaveFile file(m_dir->filePath(QStringLiteral("run/network-address.json")));
            QVERIFY(file.open(QIODevice::WriteOnly));
            file.write(QByteArray("{\"networks\": [") + networks + "]}");
            QVERIFY(file.commit());
        };
        address("{\"uuid\": \"a\"}");
        write({{QStringLiteral("a")}});
        const auto question = make();
        QTest::qWait(500);
        QVERIFY(m_shown.isEmpty());
        address("");
        QTRY_COMPARE(m_shown.size(), 1);
        // The address runs out while the question is on the screen.
        address("{\"uuid\": \"a\"}");
        QTRY_COMPARE(m_cancelled, 1);
    }

    void comesBackAfterAnotherPrompt()
    {
        write({{QStringLiteral("a")}});
        const auto question = make();
        QTRY_COMPARE(m_shown.size(), 1);
        question->dropped();
        question->check();
        QCOMPARE(m_shown.size(), 2);
        QCOMPARE(m_cancelled, 0);
    }

    void twoNetworksOneAtATime()
    {
        write({{QStringLiteral("a")}, {QStringLiteral("b")}});
        const auto question = make();
        QTRY_COMPARE(m_shown, QStringList{QStringLiteral("a")});
        question->settled(QStringLiteral("a"));
        QTRY_COMPARE(m_shown, (QStringList{QStringLiteral("a"), QStringLiteral("b")}));
    }
};

QTEST_GUILESS_MAIN(NetworkQuestionTest)
#include "networkquestion_test.moc"
