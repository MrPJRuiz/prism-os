/*
    SPDX-FileCopyrightText: 2026 Wild OS Developers <dev@wildos.io>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QPointF>

#include <chrono>
#include <cmath>

namespace PrismOS
{

// Windows' double click on a resize edge: two clicks in about the same
// spot, soon after each other. Each press on an edge also starts a resize,
// so a press that is dragged is a resize and not a click. Counting presses
// alone made a quick press, let go and press again to drag the edge end
// with the window at full height (#393).
class EdgeClicks
{
public:
    // How far the pointer may drift within a click and between the two.
    static constexpr qreal slop = 4;

    // A press on the edge of the window `target` stands for.
    void press(const QPointF &at, std::chrono::microseconds time, std::chrono::microseconds interval, const void *target)
    {
        const bool second = m_clicks == 1 && target == m_target && time - m_firstTime <= interval && near(at, m_firstAt);
        if (second) {
            m_pressed = Pressed::Second;
        } else {
            m_pressed = Pressed::First;
            m_clicks = 0;
            m_target = target;
            m_firstAt = at;
            m_firstTime = time;
        }
        m_pressAt = at;
    }

    // True when this release ends a double click.
    bool release(const QPointF &at)
    {
        const Pressed pressed = m_pressed;
        m_pressed = Pressed::None;
        const bool click = near(at, m_pressAt);
        if (pressed == Pressed::First) {
            m_clicks = click ? 1 : 0;
            return false;
        }
        m_clicks = 0;
        return pressed == Pressed::Second && click;
    }

    // Anything else in between: a press elsewhere, another button.
    void reset()
    {
        m_pressed = Pressed::None;
        m_clicks = 0;
        m_target = nullptr;
    }

    const void *target() const
    {
        return m_target;
    }

private:
    enum class Pressed {
        None,
        First,
        Second,
    };

    static bool near(const QPointF &a, const QPointF &b)
    {
        return std::abs(a.x() - b.x()) <= slop && std::abs(a.y() - b.y()) <= slop;
    }

    Pressed m_pressed = Pressed::None;
    int m_clicks = 0;
    const void *m_target = nullptr;
    QPointF m_firstAt;
    QPointF m_pressAt;
    std::chrono::microseconds m_firstTime{0};
};

}
