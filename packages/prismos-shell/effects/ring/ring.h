/*
    SPDX-FileCopyrightText: 2026 Wild OS Developers <dev@wildos.io>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <effect/effectwindow.h>

#include <QVector4D>

#include <memory>

// The ring round a window's frame, shared by the outline (Settings >
// Accessibility) and the Windows mode border (Settings > Windows apps).
namespace KWin
{
class GLShader;
class RenderTarget;
class RenderViewport;
class WindowPaintData;
class WindowPrePaintData;
}

namespace KWin::PrismOS
{

// The Prism OS title bar and the corner effect round windows to this
// (packages/prismos-branding/files/aurorae/generate.py).
inline constexpr qreal decoratedRadius = 14.0;

// Set by the corner effect on a window without a decoration whose corners
// it cuts, to their radius, so a ring round it curves the same way.
inline constexpr int CornerRadiusRole = 7714;
// Set by the Windows mode border on each window it marks, to the border's
// width, so the outline is drawn round it rather than over it.
inline constexpr int BorderWidthRole = 7715;

// All in logical pixels, with straight colours.
struct Ring {
    // Just inside the frame, for a maximised or snapped window, which has no
    // room round it.
    bool inset = false;
    qreal radius = 0;
    // Left free between the frame and the line.
    qreal offset = 0;
    qreal width = 0;
    // A contrasting line on the far side of the coloured one.
    qreal edgeWidth = 0;
    QVector4D colour;
    QVector4D edgeColour;
};

bool isMaximisedOrSnapped(EffectWindow *w);

// Lifts KWin's clip to the window's own extent for one whose ring reaches
// past it. A window with a shadow covers its ring; one without needs this,
// at the cost of not hiding the windows under it.
void makeRoom(EffectWindow *w, WindowPrePaintData &data, const QRectF &ring);

class RingPainter
{
public:
    RingPainter();
    ~RingPainter();

    // Call from drawWindow, once the window itself is drawn.
    void draw(const RenderTarget &renderTarget, const RenderViewport &viewport, EffectWindow *w, const QRegion &region, const WindowPaintData &data, const Ring &ring);

private:
    bool ensureShader();

    std::unique_ptr<GLShader> m_shader;
    bool m_shaderFailed = false;
    int m_frameSizeLocation = -1;
    int m_radiusLocation = -1;
    int m_insetLocation = -1;
    int m_offsetLocation = -1;
    int m_mainWidthLocation = -1;
    int m_edgeWidthLocation = -1;
    int m_mainColourLocation = -1;
    int m_edgeColourLocation = -1;
    int m_devicePixelLocation = -1;
};

}
