/*
    SPDX-FileCopyrightText: 2026 Wild OS Developers <dev@wildos.io>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "clicks.h"

#include <QTest>

using namespace std::chrono_literals;
using PrismOS::EdgeClicks;

namespace
{
constexpr std::chrono::microseconds interval = 400ms;
const int windowA = 0;
const int windowB = 1;
}

class EdgeClicksTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void doubleClickToggles()
    {
        EdgeClicks clicks;
        clicks.press({100, 500}, 1000ms, interval, &windowA);
        QVERIFY(!clicks.release({100, 500}));
        clicks.press({101, 501}, 1200ms, interval, &windowA);
        QVERIFY(clicks.release({101, 500}));
    }

    // #393: click the edge, then press again straight away and drag it.
    void clickThenDragIsAResize()
    {
        EdgeClicks clicks;
        clicks.press({100, 500}, 1000ms, interval, &windowA);
        QVERIFY(!clicks.release({100, 500}));
        clicks.press({100, 500}, 1150ms, interval, &windowA);
        QVERIFY(!clicks.release({100, 620}));
    }

    // A small drag that ends where a second press lands is no click either.
    void dragThenClickIsNotADoubleClick()
    {
        EdgeClicks clicks;
        clicks.press({100, 500}, 1000ms, interval, &windowA);
        QVERIFY(!clicks.release({100, 540}));
        clicks.press({100, 500}, 1100ms, interval, &windowA);
        QVERIFY(!clicks.release({100, 500}));
    }

    void tooSlow()
    {
        EdgeClicks clicks;
        clicks.press({100, 500}, 1000ms, interval, &windowA);
        QVERIFY(!clicks.release({100, 500}));
        clicks.press({100, 500}, 1500ms, interval, &windowA);
        QVERIFY(!clicks.release({100, 500}));
    }

    void tooFarApart()
    {
        EdgeClicks clicks;
        clicks.press({100, 500}, 1000ms, interval, &windowA);
        QVERIFY(!clicks.release({100, 500}));
        clicks.press({120, 500}, 1100ms, interval, &windowA);
        QVERIFY(!clicks.release({120, 500}));
    }

    void otherWindow()
    {
        EdgeClicks clicks;
        clicks.press({100, 500}, 1000ms, interval, &windowA);
        QVERIFY(!clicks.release({100, 500}));
        clicks.press({100, 500}, 1100ms, interval, &windowB);
        QVERIFY(!clicks.release({100, 500}));
    }

    void somethingInBetween()
    {
        EdgeClicks clicks;
        clicks.press({100, 500}, 1000ms, interval, &windowA);
        QVERIFY(!clicks.release({100, 500}));
        clicks.reset();
        clicks.press({100, 500}, 1100ms, interval, &windowA);
        QVERIFY(!clicks.release({100, 500}));
    }

    // Three quick clicks toggle once; the third starts a new pair.
    void tripleClick()
    {
        EdgeClicks clicks;
        clicks.press({100, 500}, 1000ms, interval, &windowA);
        QVERIFY(!clicks.release({100, 500}));
        clicks.press({100, 500}, 1100ms, interval, &windowA);
        QVERIFY(clicks.release({100, 500}));
        clicks.press({100, 500}, 1200ms, interval, &windowA);
        QVERIFY(!clicks.release({100, 500}));
    }

    // A release with no press seen (the press went to something else).
    void releaseAlone()
    {
        EdgeClicks clicks;
        QVERIFY(!clicks.release({100, 500}));
    }
};

QTEST_GUILESS_MAIN(EdgeClicksTest)

#include "edgeclickstest.moc"
