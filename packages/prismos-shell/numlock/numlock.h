/*
    SPDX-FileCopyrightText: 2026 Wild OS Developers <dev@wildos.io>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <effect/globals.h>
#include <plugin.h>

#include <QString>

namespace PrismOS
{

// Num Lock stays as it was left through restarts and signing in and out,
// as on Windows (#349). KWin starts every session with it off unless
// Settings > Keyboard says On or Off; for "As it was" this keeps the last
// state in ~/.local/state/prismos/numlock and puts it back as KWin starts.
// The sign-in screen's KWin runs it too, and greeter-access hands the state
// between the sign-in screen and the account, so the light carries across
// signing in, as one keyboard would.
class NumLock : public KWin::Plugin
{
    Q_OBJECT

public:
    NumLock();

private:
    void restore();
    void ledsChanged(KWin::LEDs leds);

    QString m_path;
    bool m_on = false;
};

}
