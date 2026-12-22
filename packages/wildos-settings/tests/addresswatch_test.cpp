#include "addresswatch.h"

#include <QTest>

// When "This network isn't giving your PC an address" is said, and when it
// must not be.
class AddressWatchTest : public QObject
{
    Q_OBJECT

private:
    static AddressWatch::Look look(uint state, bool served = false, const QString &uuid = QStringLiteral("home"), bool wifi = true)
    {
        AddressWatch::Look l;
        l.state = state;
        l.uuid = uuid;
        l.name = uuid;
        l.wifi = wifi;
        l.expected = true;
        l.served = served;
        return l;
    }
    const QString dev = QStringLiteral("wlan0");

private Q_SLOTS:
    void saidOnceAfterTheWait()
    {
        AddressWatch w;
        w.see(dev, look(70), 1000);
        w.see(dev, look(100), 1000 + AddressWatch::wifiWait - 1);
        QVERIFY(w.problems().isEmpty());
        w.see(dev, look(100), 1000 + AddressWatch::wifiWait);
        QCOMPARE(w.problems().size(), 1);
        const qint64 episode = w.problems().constFirst().episode;
        w.see(dev, look(100), 500000);
        QCOMPARE(w.problems().constFirst().episode, episode);
    }

    void quietOnceServed()
    {
        AddressWatch w;
        w.see(dev, look(70), 1000);
        w.see(dev, look(100, true), 5000);
        QVERIFY(!w.open());
        // The address ran out later on a network that stayed up.
        w.see(dev, look(100), 100000);
        w.see(dev, look(100), 100000 + AddressWatch::wifiWait);
        QCOMPARE(w.problems().size(), 1);
        w.see(dev, look(100, true), 200000);
        QVERIFY(w.problems().isEmpty());
    }

    void quietWhenNotExpected()
    {
        AddressWatch w;
        AddressWatch::Look l = look(100);
        l.expected = false;
        w.see(dev, l, 1000);
        w.see(dev, l, 900000);
        QVERIFY(!w.open());
    }

    void refusalIsSaidSooner()
    {
        AddressWatch w;
        w.see(dev, look(70), 1000);
        QCOMPARE(w.waitingSince(dev), qint64(1000));
        w.setRefused(dev, true);
        w.see(dev, look(100), 1000 + AddressWatch::refusedWait);
        QCOMPARE(w.problems().size(), 1);
        QVERIFY(w.problems().constFirst().refused);
        QCOMPARE(w.waitingSince(dev), qint64(0));
    }

    // NetworkManager gives up on a cable and starts again by itself.
    void retriesAreOneProblem()
    {
        AddressWatch w;
        const QString cable = QStringLiteral("cable");
        w.see(dev, look(70, false, cable, false), 1000);
        w.see(dev, look(70, false, cable, false), 1000 + AddressWatch::wifiWait);
        QVERIFY(w.problems().isEmpty());
        w.see(dev, look(70, false, cable, false), 1000 + AddressWatch::wiredWait);
        QCOMPARE(w.problems().size(), 1);
        const qint64 episode = w.problems().constFirst().episode;
        w.see(dev, look(120, false, QString(), false), 46000);
        w.see(dev, look(30, false, QString(), false), 47000);
        w.see(dev, look(40, false, cable, false), 48000);
        w.see(dev, look(70, false, cable, false), 49000);
        QCOMPARE(w.problems().constFirst().episode, episode);
        w.see(dev, look(30, false, QString(), false), 100000);
        w.see(dev, look(30, false, QString(), false), 100000 + AddressWatch::idleLimit);
        QVERIFY(w.problems().isEmpty());
    }

    void anotherNetworkStartsOver()
    {
        AddressWatch w;
        w.see(dev, look(100), 1000);
        w.see(dev, look(100), 1000 + AddressWatch::wifiWait);
        const qint64 episode = w.problems().constFirst().episode;
        w.see(dev, look(70, false, QStringLiteral("cafe")), 60000);
        QVERIFY(w.problems().isEmpty());
        w.see(dev, look(100, false, QStringLiteral("cafe")), 60000 + AddressWatch::wifiWait);
        QVERIFY(w.problems().constFirst().episode != episode);
        w.stopped(dev);
        QVERIFY(!w.open());
    }

    void reasons()
    {
        QVERIFY(AddressWatch::stillTrying(5));
        QVERIFY(AddressWatch::stillTrying(60));
        QVERIFY(!AddressWatch::stillTrying(39)); // disconnected by the person
        QVERIFY(!AddressWatch::stillTrying(37)); // sleep
        QVERIFY(!AddressWatch::stillTrying(40)); // cable out
        QVERIFY(!AddressWatch::stillTrying(53)); // Wi-Fi out of range
    }

    // Lines from the report on #386.
    void refusalInTheLog()
    {
        const QString start = QStringLiteral("<info>  [1.4] device (wlan0): state change: config -> ip-config (reason 'none', managed-type: 'full')\n"
                                             "<info>  [1.5] dhcp4 (wlan0): activation: beginning transaction (timeout in 45 seconds)\n");
        const QString no = QStringLiteral("<info>  [1.6] dhcp4 (wlan0): state changed no lease\n");
        const QString yes = QStringLiteral("<info>  [1.7] dhcp4 (wlan0): state changed new lease, address=192.168.1.5\n");
        const QString leaving = QStringLiteral("<info>  [2.1] dhcp4 (wlan0): canceled DHCP transaction\n"
                                               "<info>  [2.1] dhcp4 (wlan0): activation: beginning transaction (timeout in 45 seconds)\n"
                                               "<info>  [2.1] dhcp4 (wlan0): state changed no lease\n");
        QVERIFY(AddressWatch::refusedInLog(start + no, dev));
        QVERIFY(!AddressWatch::refusedInLog(start, dev));
        QVERIFY(!AddressWatch::refusedInLog(start + no + yes, dev));
        QVERIFY(!AddressWatch::refusedInLog(leaving, dev));
        QVERIFY(!AddressWatch::refusedInLog(start + yes + leaving + start, dev));
        QVERIFY(AddressWatch::refusedInLog(leaving + start + no, dev));
        QVERIFY(!AddressWatch::refusedInLog(start + no, QStringLiteral("eth0")));
    }
};

QTEST_GUILESS_MAIN(AddressWatchTest)
#include "addresswatch_test.moc"
