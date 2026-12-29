/*
    SPDX-FileCopyrightText: 2026 Prism OS Developers <dev@prismos.io>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include "lidtouchpadstate.h"

#include <input_event.h>
#include <input_event_spy.h>
#include <plugin.h>

namespace PrismOS
{

// Some HP laptops press their touchpad off key as the lid closes and never
// the matching on key as it opens (#685), so the touchpad stays off until
// someone finds the switch in Settings with a keyboard. libinput already
// ignores the touchpad while the lid is shut, so the key does nothing useful.
class LidTouchpad : public KWin::Plugin, public KWin::InputEventSpy
{
    Q_OBJECT

public:
    LidTouchpad();

    void keyboardKey(KWin::KeyboardKeyEvent *event) override;
    void switchEvent(KWin::SwitchEvent *event) override;

private:
    LidTouchpadState m_state;
};

}
