/*
    SPDX-FileCopyrightText: 2026 Wild OS Developers <dev@wildos.io>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "outline.h"

#include "../focus/focus.h"

#include <core/output.h>
#include <effect/effecthandler.h>
#include <effect/effectwindow.h>
#include <window.h>

#include <KConfigGroup>
#include <KSharedConfig>

#include <cmath>

namespace KWin
{

// The line round a window not in use, the contrasting edge outside it, and
// the accent ring round the window in use, in logical pixels.
static constexpr qreal s_lineWidth = 1.5;
static constexpr qreal s_edgeWidth = 1.0;
static constexpr qreal s_focusWidth = 4.0;
// GTK and browsers draw their own corners at about this.
static constexpr qreal s_clientRadius = 12.0;

// What the Windows mode border takes up round the window.
static qreal borderWidth(EffectWindow *w)
{
    return w->data(PrismOS::BorderWidthRole).toReal();
}

static QColor readRgb(const KConfigGroup &group, const char *key)
{
    const QStringList rgb = group.readEntry(key, QString()).split(QLatin1Char(','));
    if (rgb.size() < 3) {
        return QColor();
    }
    return QColor(rgb[0].trimmed().toInt(), rgb[1].trimmed().toInt(), rgb[2].trimmed().toInt());
}

static qreal luminance(const QColor &c)
{
    const auto f = [](qreal v) {
        return v <= 0.03928 ? v / 12.92 : std::pow((v + 0.055) / 1.055, 2.4);
    };
    return 0.2126 * f(c.redF()) + 0.7152 * f(c.greenF()) + 0.0722 * f(c.blueF());
}

static qreal contrast(const QColor &a, const QColor &b)
{
    const qreal la = luminance(a);
    const qreal lb = luminance(b);
    return (std::max(la, lb) + 0.05) / (std::min(la, lb) + 0.05);
}

// The accent moved lighter or darker until it stands 3:1 against the
// window colour, the contrast WCAG asks of a focus indicator. Light pastel
// accents such as Glacier would otherwise fade into a light theme.
static QColor readableAccent(QColor accent, const QColor &window)
{
    const bool lightWindow = window.lightnessF() >= 0.5;
    float h, s, l, a;
    accent.getHslF(&h, &s, &l, &a);
    for (int i = 0; i < 50 && contrast(accent, window) < 3.0; ++i) {
        l = std::clamp(l + (lightWindow ? -0.02f : 0.02f), 0.0f, 1.0f);
        accent = QColor::fromHslF(h, s, l);
    }
    return accent;
}

static QVector4D straight(const QColor &c, qreal alpha)
{
    return QVector4D(c.redF(), c.greenF(), c.blueF(), alpha);
}

OutlineEffect::OutlineEffect()
{
    reconfigure(ReconfigureAll);

    m_globalsWatcher = KConfigWatcher::create(KSharedConfig::openConfig(QStringLiteral("kdeglobals")));
    connect(m_globalsWatcher.data(), &KConfigWatcher::configChanged, this, [this] {
        readColours();
        effects->addRepaintFull();
    });

    connect(effects, &EffectsHandler::windowActivated, this, [this](EffectWindow *w) {
        setFocus(PrismOS::focusAfterActivation(w, m_focus));
    });
    connect(effects, &EffectsHandler::windowAdded, this, &OutlineEffect::track);
    connect(effects, &EffectsHandler::windowClosed, this, [this](EffectWindow *w) {
        repaintRing(w);
        if (m_focus == w) {
            // Back to the window a closing dialog belongs to, as KWin does,
            // without a frame with no ring at all in between.
            setFocus(PrismOS::focusAfterClosing(w));
        }
    });
    connect(effects, &EffectsHandler::windowDeleted, this, [this](EffectWindow *w) {
        m_progress.remove(w);
        if (m_focus == w) {
            m_focus = nullptr;
        }
    });
    connect(effects, &EffectsHandler::windowDataChanged, this, [](EffectWindow *w, int role) {
        // The ring moves in or out, or curves differently.
        if (role == PrismOS::BorderWidthRole || role == PrismOS::CornerRadiusRole) {
            effects->addRepaintFull();
        }
    });
    connect(effects, &EffectsHandler::screenLockingChanged, this, [] {
        effects->addRepaintFull();
    });

    const auto windows = effects->stackingOrder();
    for (EffectWindow *w : windows) {
        track(w);
    }
    m_focus = PrismOS::focusAfterActivation(effects->activeWindow(), nullptr);
    if (m_focus) {
        m_progress.insert(m_focus, 1.0);
    }
    effects->addRepaintFull();
}

OutlineEffect::~OutlineEffect()
{
    effects->addRepaintFull();
}

void OutlineEffect::track(EffectWindow *w)
{
    connect(w, &EffectWindow::windowFrameGeometryChanged, this, [this](EffectWindow *w, const QRectF &old) {
        // A window without a shadow has nothing of its own painted where
        // its outline was, so the old place is cleared by hand.
        effects->addRepaint(ringRect(w, old).toAlignedRect());
        repaintRing(w);
    });
    connect(w, &EffectWindow::windowFullScreenChanged, this, &OutlineEffect::repaintRing);
    connect(w, &EffectWindow::windowMaximizedStateChanged, this, [this](EffectWindow *w) {
        repaintRing(w);
    });
    connect(w, &EffectWindow::minimizedChanged, this, [this](EffectWindow *w) {
        // KWin only says which window is next if there is one.
        if (w == m_focus && w->isMinimized()) {
            setFocus(nullptr);
        }
        repaintRing(w);
    });
    repaintRing(w);
}

bool OutlineEffect::supported()
{
    return effects->isOpenGLCompositing();
}

void OutlineEffect::reconfigure(ReconfigureFlags flags)
{
    Q_UNUSED(flags)
    m_duration = animationTime(std::chrono::milliseconds(150));
    KSharedConfig::Ptr config = KSharedConfig::openConfig(QStringLiteral("kwinrc"));
    config->reparseConfiguration();
    m_fillingScreen = config->group(QStringLiteral("Effect-prismos_outline")).readEntry("Maximised", true);
    readColours();
    effects->addRepaintFull();
}

void OutlineEffect::readColours()
{
    KSharedConfig::Ptr config = KSharedConfig::openConfig(QStringLiteral("kdeglobals"));
    config->reparseConfiguration();
    QColor window = readRgb(config->group(QStringLiteral("Colors:Window")), "BackgroundNormal");
    if (!window.isValid()) {
        window = QColor(29, 31, 35);
    }
    QColor accent = readRgb(config->group(QStringLiteral("General")), "AccentColor");
    if (!accent.isValid()) {
        accent = readRgb(config->group(QStringLiteral("Colors:Selection")), "BackgroundNormal");
    }
    if (!accent.isValid()) {
        accent = QColor(0x8f, 0xb4, 0xff);
    }
    m_accent = straight(readableAccent(accent, window), 1.0);
    if (window.lightnessF() >= 0.5) {
        m_line = straight(QColor(29, 31, 35), 0.75);
        m_edge = straight(Qt::white, 0.7);
    } else {
        m_line = straight(Qt::white, 0.75);
        m_edge = straight(Qt::black, 0.6);
    }
}

bool OutlineEffect::outlined(EffectWindow *w) const
{
    if (!PrismOS::isWorkWindow(w) || w->isDeleted() || w->isMinimized() || w->isFullScreen()) {
        return false;
    }
    if (!m_fillingScreen && fillsScreen(w)) {
        return false;
    }
    // Minimise and restore animations bend the window into the taskbar;
    // an outline that kept its shape would hang in the air.
    if (w->data(WindowMinimizedGrabRole).value<void *>() || w->data(WindowUnminimizedGrabRole).value<void *>()) {
        return false;
    }
    return true;
}

// Maximised, or sized to cover its screen as games and players in their own
// full screen mode do without telling KWin.
bool OutlineEffect::fillsScreen(EffectWindow *w) const
{
    const Window *window = w->window();
    if (window && window->maximizeMode() == MaximizeFull) {
        return true;
    }
    const Output *screen = w->screen();
    return screen && w->frameGeometry().toAlignedRect().contains(screen->geometry());
}

OutlineEffect::Shape OutlineEffect::shapeFor(EffectWindow *w) const
{
    if (PrismOS::isMaximisedOrSnapped(w)) {
        return Shape{.inset = true, .radius = 0};
    }
    if (w->hasDecoration()) {
        return Shape{.inset = false, .radius = PrismOS::decoratedRadius};
    }
    const QVariant cut = w->data(PrismOS::CornerRadiusRole);
    return Shape{.inset = false, .radius = cut.isValid() ? cut.toReal() : s_clientRadius};
}

QRectF OutlineEffect::ringRect(EffectWindow *w, const QRectF &frame) const
{
    if (shapeFor(w).inset) {
        return frame;
    }
    const qreal reach = borderWidth(w) + s_focusWidth + s_edgeWidth + 1.0;
    return frame.adjusted(-reach, -reach, reach, reach);
}

void OutlineEffect::repaintRing(EffectWindow *w)
{
    if (w) {
        effects->addRepaint(ringRect(w, w->frameGeometry()).toAlignedRect());
    }
}

void OutlineEffect::setFocus(EffectWindow *w)
{
    if (w == m_focus) {
        return;
    }
    repaintRing(m_focus);
    m_focus = w;
    if (w && !m_progress.contains(w)) {
        m_progress.insert(w, 0.0);
    }
    repaintRing(w);
    m_animating = true;
}

void OutlineEffect::prePaintScreen(ScreenPrePaintData &data, std::chrono::milliseconds presentTime)
{
    if (m_animating) {
        const qreal elapsed = m_lastPresent.count() ? qreal((presentTime - m_lastPresent).count()) : 0.0;
        const qreal step = m_duration > 0 ? elapsed / m_duration : 1.0;
        bool moving = false;
        for (auto it = m_progress.begin(); it != m_progress.end(); ++it) {
            const qreal target = it.key() == m_focus ? 1.0 : 0.0;
            if (it.value() < target) {
                it.value() = std::min(target, it.value() + step);
            } else if (it.value() > target) {
                it.value() = std::max(target, it.value() - step);
            }
            moving = moving || it.value() != target;
        }
        m_animating = moving;
        m_lastPresent = presentTime;
    }
    effects->prePaintScreen(data, presentTime);
}

void OutlineEffect::postPaintScreen()
{
    for (auto it = m_progress.begin(); it != m_progress.end();) {
        const qreal target = it.key() == m_focus ? 1.0 : 0.0;
        if (it.value() != target) {
            repaintRing(it.key());
        }
        if (it.value() <= 0.0 && target <= 0.0) {
            it = m_progress.erase(it);
        } else {
            ++it;
        }
    }
    if (!m_animating) {
        m_lastPresent = std::chrono::milliseconds::zero();
    }
    effects->postPaintScreen();
}

void OutlineEffect::prePaintWindow(EffectWindow *w, WindowPrePaintData &data, std::chrono::milliseconds presentTime)
{
    // The ring's own repaints are asked for when it changes (focus, moves,
    // the animation), so nothing is added to the window's damage here.
    if (outlined(w)) {
        PrismOS::makeRoom(w, data, ringRect(w, w->frameGeometry()));
    }
    effects->prePaintWindow(w, data, presentTime);
}

void OutlineEffect::drawWindow(const RenderTarget &renderTarget, const RenderViewport &viewport, EffectWindow *w, int mask, const QRegion &region, WindowPaintData &data)
{
    effects->drawWindow(renderTarget, viewport, w, mask, region, data);

    // A window blurred in the background loses its outline as it blurs:
    // a sharp line round a soft window draws the eye away from the window
    // in use, which is what both settings are for.
    const qreal opacity = data.opacity() * (1.0 - std::clamp(w->data(PrismOS::BlurProgressRole).toReal(), 0.0, 1.0));

    if (!outlined(w) || opacity <= 0) {
        return;
    }

    const Shape shape = shapeFor(w);
    const qreal focus = m_progress.value(w, 0.0);
    QVector4D main = m_line + (m_accent - m_line) * focus;
    main.setW(main.w() * opacity);
    QVector4D edge = m_edge;
    edge.setW(edge.w() * opacity);
    m_ring.draw(renderTarget, viewport, w, region, data,
                PrismOS::Ring{
                    .inset = shape.inset,
                    .radius = shape.radius,
                    .offset = borderWidth(w),
                    .width = s_lineWidth + (s_focusWidth - s_lineWidth) * focus,
                    .edgeWidth = s_edgeWidth,
                    .colour = main,
                    .edgeColour = edge,
                });
}

bool OutlineEffect::isActive() const
{
    return !effects->isScreenLocked();
}

int OutlineEffect::requestedEffectChainPosition() const
{
    // Before the background blur (58), so the outline is drawn on top of a
    // window as it blurs rather than blurred with it, and before the corner
    // effect (60).
    return 55;
}

KWIN_EFFECT_FACTORY_SUPPORTED(OutlineEffect, "metadata.json", return OutlineEffect::supported();)

} // namespace KWin

#include "outline.moc"
