/*
    SPDX-FileCopyrightText: 2026 Prism OS Developers <dev@prismos.io>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "../lidtouchpad/lidtouchpadstate.h"

#include <QTest>

using PrismOS::LidTouchpadState;
using namespace std::chrono_literals;

class LidTouchpadTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void keyWithTheLidShut()
    {
        LidTouchpadState state;
        state.lidClosed(10s);
        state.turnedOff(10s + 300ms);
        QVERIFY(state.lidOpened());
        QVERIFY(!state.lidOpened());
    }
    void keyJustBeforeTheLid()
    {
        LidTouchpadState state;
        state.turnedOff(10s);
        state.lidClosed(10s + 400ms);
        QVERIFY(state.lidOpened());
    }
    void ownersChoiceStays()
    {
        LidTouchpadState state;
        state.turnedOff(10s);
        state.lidClosed(60s);
        QVERIFY(!state.lidOpened());
    }
    void turnedBackOnMeanwhile()
    {
        LidTouchpadState state;
        state.lidClosed(10s);
        state.turnedOff(10s + 300ms);
        state.chosen();
        QVERIFY(!state.lidOpened());
    }
    void justTheLid()
    {
        LidTouchpadState state;
        state.lidClosed(10s);
        QVERIFY(!state.lidOpened());
    }
    void everyTime()
    {
        LidTouchpadState state;
        for (int i = 0; i < 3; ++i) {
            state.lidClosed(10s * (i + 1));
            state.turnedOff(10s * (i + 1) + 100ms);
            QVERIFY(state.lidOpened());
        }
    }
};

QTEST_GUILESS_MAIN(LidTouchpadTest)

#include "lidtouchpadtest.moc"
