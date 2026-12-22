/*
    SPDX-FileCopyrightText: 2026 Wild OS Developers <dev@wildos.io>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "windowsborder.h"

#include "../focus/focus.h"
#include "../focus/windowsapp.h"

#include <core/output.h>
#include <effect/effecthandler.h>
#include <effect/effectwindow.h>
#include <window.h>

#include <KConfigGroup>
#include <KSharedConfig>

#include <QColor>

namespace KWin
{

// The border and the thin dark line outside it, which keeps a pastel colour
// visible on a light wallpaper, in logical pixels.
static constexpr qreal s_width = 3.0;
static constexpr qreal s_edgeWidth = 1.0;
static constexpr qreal s_edgeAlpha = 0.35;
// prismos-rdp's loading window draws its own corners at this.
static constexpr qreal s_loadingRadius = 12.0;
// The accent called Dusk, and Settings' default too (accesscore.cpp).
static constexpr QRgb s_defaultColour = 0xfff2a08a;

WindowsBorderEffect::WindowsBorderEffect()
{
    reconfigure(ReconfigureAll);

    connect(effects, &EffectsHandler::windowAdded, this, &WindowsBorderEffect::track);
    connect(effects, &EffectsHandler::windowClosed, this, &WindowsBorderEffect::repaintRing);
    connect(effects, &EffectsHandler::windowDeleted, this, [this](EffectWindow *w) {
        m_windows.remove(w);
    });
    // KWin repaints a window's own area when it is raised, hidden or shown;
    // the border lies outside it.
    connect(effects, &EffectsHandler::stackingOrderChanged, this, &WindowsBorderEffect::repaintAll);
    connect(effects, &EffectsHandler::desktopChanged, this, &WindowsBorderEffect::repaintAll);
    connect(effects, &EffectsHandler::showingDesktopChanged, this, &WindowsBorderEffect::repaintAll);
    connect(effects, &EffectsHandler::windowDataChanged, this, [this](EffectWindow *w, int role) {
        if (role == PrismOS::CornerRadiusRole) {
            repaintRing(w);
        }
    });

    const auto windows = effects->stackingOrder();
    for (EffectWindow *w : windows) {
        track(w);
    }
}

WindowsBorderEffect::~WindowsBorderEffect()
{
    for (EffectWindow *w : std::as_const(m_windows)) {
        w->setData(PrismOS::BorderWidthRole, QVariant());
        repaintRing(w);
    }
}

bool WindowsBorderEffect::supported()
{
    return effects->isOpenGLCompositing();
}

void WindowsBorderEffect::reconfigure(ReconfigureFlags flags)
{
    Q_UNUSED(flags)
    KSharedConfig::Ptr config = KSharedConfig::openConfig(QStringLiteral("kwinrc"));
    config->reparseConfiguration();
    QColor colour(config->group(QStringLiteral("Effect-prismos_windowsborder")).readEntry("Colour", QString()));
    if (!colour.isValid()) {
        colour = QColor(s_defaultColour);
    }
    m_colour = QVector4D(colour.redF(), colour.greenF(), colour.blueF(), 1.0);
    repaintAll();
}

void WindowsBorderEffect::track(EffectWindow *w)
{
    connect(w, &EffectWindow::windowFrameGeometryChanged, this, [this](EffectWindow *w, const QRectF &old) {
        if (m_windows.contains(w)) {
            effects->addRepaint(ringRect(w, old).toAlignedRect());
            repaintRing(w);
        }
    });
    connect(w, &EffectWindow::windowFullScreenChanged, this, &WindowsBorderEffect::repaintRing);
    connect(w, &EffectWindow::windowMaximizedStateChanged, this, &WindowsBorderEffect::repaintRing);
    connect(w, &EffectWindow::minimizedChanged, this, &WindowsBorderEffect::repaintRing);
    connect(w, &EffectWindow::windowHiddenChanged, this, &WindowsBorderEffect::repaintRing);
    connect(w, &EffectWindow::windowDesktopsChanged, this, &WindowsBorderEffect::repaintRing);
    if (Window *window = w->window()) {
        // A window can be shown before Windows mode knows which app it is.
        connect(window, &Window::desktopFileNameChanged, this, [this, w] {
            update(w);
        });
    }
    update(w);
}

void WindowsBorderEffect::update(EffectWindow *w)
{
    const Window *window = w->window();
    // The Windows desktop in a window of its own has the bare name.
    const bool ours = window && (PrismOS::isWindowsApp(window) || window->desktopFileName() == QLatin1String("prismos-winmode"));
    if (ours == m_windows.contains(w)) {
        return;
    }
    if (ours) {
        m_windows.insert(w);
        w->setData(PrismOS::BorderWidthRole, s_width + s_edgeWidth);
        repaintRing(w);
    } else {
        repaintRing(w);
        m_windows.remove(w);
        w->setData(PrismOS::BorderWidthRole, QVariant());
    }
}

bool WindowsBorderEffect::bordered(EffectWindow *w) const
{
    if (!m_windows.contains(w) || !PrismOS::isWorkWindow(w) || w->isDeleted() || w->isMinimized() || w->isFullScreen()) {
        return false;
    }
    // As the outline: a border that kept its shape would hang in the air
    // while the window bends into the taskbar.
    return !w->data(WindowMinimizedGrabRole).value<void *>() && !w->data(WindowUnminimizedGrabRole).value<void *>();
}

qreal WindowsBorderEffect::radiusFor(EffectWindow *w) const
{
    if (w->hasDecoration()) {
        return PrismOS::decoratedRadius;
    }
    const QVariant cut = w->data(PrismOS::CornerRadiusRole);
    if (cut.isValid()) {
        return cut.toReal();
    }
    return PrismOS::isSolid(w->window()) ? 0.0 : s_loadingRadius;
}

QRectF WindowsBorderEffect::ringRect(EffectWindow *w, const QRectF &frame) const
{
    if (PrismOS::isMaximisedOrSnapped(w)) {
        return frame;
    }
    const qreal reach = s_width + s_edgeWidth + 1.0;
    return frame.adjusted(-reach, -reach, reach, reach);
}

void WindowsBorderEffect::repaintRing(EffectWindow *w)
{
    if (m_windows.contains(w)) {
        // Always the outer reach: a window that has just been maximised or
        // snapped had its border outside until now.
        const qreal reach = s_width + s_edgeWidth + 1.0;
        effects->addRepaint(w->frameGeometry().adjusted(-reach, -reach, reach, reach).toAlignedRect());
    }
}

void WindowsBorderEffect::repaintAll()
{
    for (EffectWindow *w : std::as_const(m_windows)) {
        repaintRing(w);
    }
}

void WindowsBorderEffect::prePaintWindow(EffectWindow *w, WindowPrePaintData &data, std::chrono::milliseconds presentTime)
{
    if (bordered(w)) {
        PrismOS::makeRoom(w, data, ringRect(w, w->frameGeometry()));
    }
    effects->prePaintWindow(w, data, presentTime);
}

void WindowsBorderEffect::drawWindow(const RenderTarget &renderTarget, const RenderViewport &viewport, EffectWindow *w, int mask, const QRegion &region, WindowPaintData &data)
{
    effects->drawWindow(renderTarget, viewport, w, mask, region, data);

    if (!bordered(w) || data.opacity() <= 0) {
        return;
    }
    const bool inset = PrismOS::isMaximisedOrSnapped(w);
    QVector4D colour = m_colour;
    colour.setW(data.opacity());
    m_ring.draw(renderTarget, viewport, w, region, data,
                PrismOS::Ring{
                    .inset = inset,
                    .radius = inset ? 0.0 : radiusFor(w),
                    .width = s_width,
                    .edgeWidth = s_edgeWidth,
                    .colour = colour,
                    .edgeColour = QVector4D(0, 0, 0, s_edgeAlpha * data.opacity()),
                });
}

bool WindowsBorderEffect::isActive() const
{
    return !m_windows.isEmpty() && !effects->isScreenLocked();
}

bool WindowsBorderEffect::blocksDirectScanout() const
{
    // Only a window that covers a screen is ever handed straight to it. One
    // of ours that does so keeps its border; a game in Prism OS keeps its
    // direct path to the screen.
    for (EffectWindow *w : m_windows) {
        if (bordered(w) && w->isVisible() && w->screen() && w->frameGeometry().toAlignedRect().contains(w->screen()->geometry())) {
            return true;
        }
    }
    return false;
}

int WindowsBorderEffect::requestedEffectChainPosition() const
{
    // Just inside the outline (55), for the outline's reasons: on top of the
    // window as the background blur (58) softens it.
    return 56;
}

KWIN_EFFECT_FACTORY_SUPPORTED(WindowsBorderEffect, "metadata.json", return WindowsBorderEffect::supported();)

} // namespace KWin

#include "windowsborder.moc"
