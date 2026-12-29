/*
    SPDX-FileCopyrightText: 2026 Prism OS Developers <dev@prismos.io>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <chrono>
#include <optional>

namespace PrismOS
{

// Whether the laptop, and not its owner, turned the touchpad off.
class LidTouchpadState
{
public:
    using Time = std::chrono::microseconds;

    // The touchpad off or toggle key went down while the touchpad was on.
    void turnedOff(Time now)
    {
        m_off = now;
        // Nobody can press it with the lid shut.
        m_byLid = m_closed;
    }
    // Any key that leaves the touchpad as its owner wants it.
    void chosen()
    {
        m_off.reset();
        m_byLid = false;
    }
    void lidClosed(Time now)
    {
        m_closed = true;
        // The key can arrive just before the lid does.
        if (m_off && now - *m_off <= Together) {
            m_byLid = true;
        }
    }
    // True when the touchpad should come back on.
    bool lidOpened()
    {
        m_closed = false;
        const bool back = m_byLid;
        chosen();
        return back;
    }

private:
    static constexpr Time Together = std::chrono::seconds(1);

    std::optional<Time> m_off;
    bool m_closed = false;
    bool m_byLid = false;
};

}
