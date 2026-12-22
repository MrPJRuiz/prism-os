/*
    SPDX-FileCopyrightText: 2026 Wild OS Developers <dev@wildos.io>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include "../ring/ring.h"

#include <effect/effect.h>

#include <QSet>
#include <QVector4D>

namespace KWin
{

// Settings > Windows apps > Windows mode > Border round Windows apps: a
// coloured line round every window that belongs to Windows mode, so a
// Firefox in Windows can be told from the one in Prism OS, as Qubes OS marks
// its windows.
//
// KWin draws it, outside the window where there is room, so nothing running
// in Windows can draw over it or take it away. The effect is only loaded
// while the setting is on, and does nothing until a Windows app opens.
class WindowsBorderEffect : public Effect
{
    Q_OBJECT

public:
    WindowsBorderEffect();
    ~WindowsBorderEffect() override;

    static bool supported();

    void reconfigure(ReconfigureFlags flags) override;
    void prePaintWindow(EffectWindow *w, WindowPrePaintData &data, std::chrono::milliseconds presentTime) override;
    void drawWindow(const RenderTarget &renderTarget, const RenderViewport &viewport, EffectWindow *w, int mask, const QRegion &region, WindowPaintData &data) override;
    bool isActive() const override;
    bool blocksDirectScanout() const override;
    int requestedEffectChainPosition() const override;

private:
    void track(EffectWindow *w);
    void update(EffectWindow *w);
    bool bordered(EffectWindow *w) const;
    qreal radiusFor(EffectWindow *w) const;
    QRectF ringRect(EffectWindow *w, const QRectF &frame) const;
    void repaintRing(EffectWindow *w);
    void repaintAll();

    PrismOS::RingPainter m_ring;
    QVector4D m_colour;
    // Windows mode's windows, by app id.
    QSet<EffectWindow *> m_windows;
};

} // namespace KWin
