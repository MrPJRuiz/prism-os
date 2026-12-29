/*
    SPDX-FileCopyrightText: 2026 Prism OS Developers <dev@prismos.io>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "lidtouchpad.h"

#include <core/inputdevice.h>
#include <input.h>

#include <algorithm>
#include <linux/input-event-codes.h>

namespace PrismOS
{

namespace
{
bool touchpadOn()
{
    const auto devices = KWin::input()->devices();
    return std::any_of(devices.begin(), devices.end(), [](KWin::InputDevice *device) {
        return device->isTouchpad() && device->isEnabled();
    });
}
}

LidTouchpad::LidTouchpad()
{
    KWin::input()->installInputEventSpy(this);
}

// Called before KWin acts on the key, so the touchpad is still as it was.
void LidTouchpad::keyboardKey(KWin::KeyboardKeyEvent *event)
{
    if (event->state != KWin::KeyboardKeyState::Pressed) {
        return;
    }
    switch (event->nativeScanCode) {
    case KEY_TOUCHPAD_OFF:
    case KEY_TOUCHPAD_TOGGLE:
        // Off already: that was the owner's choice, and stays.
        if (touchpadOn()) {
            m_state.turnedOff(event->timestamp);
        } else if (event->nativeScanCode == KEY_TOUCHPAD_TOGGLE) {
            m_state.chosen();
        }
        break;
    case KEY_TOUCHPAD_ON:
        m_state.chosen();
        break;
    }
}

void LidTouchpad::switchEvent(KWin::SwitchEvent *event)
{
    if (!event->device->isLidSwitch()) {
        return;
    }
    if (event->state == KWin::SwitchState::On) {
        m_state.lidClosed(event->timestamp);
        return;
    }
    if (!m_state.lidOpened()) {
        return;
    }
    const auto devices = KWin::input()->devices();
    for (KWin::InputDevice *device : devices) {
        if (device->isTouchpad() && !device->isEnabled()) {
            device->setEnabled(true);
        }
    }
}

}
