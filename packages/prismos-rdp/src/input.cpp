#include "input.h"
#include "client.h"
#include "keymap.h"

#include <QInputMethodEvent>
#include <QKeyEvent>

#include <freerdp/input.h>

#include <algorithm>

namespace rdpinput
{
namespace
{
constexpr quint32 backspace = 0x0E;
constexpr quint32 enter = 0x1C;

void tap(Client *client, quint32 scancode)
{
    client->sendKey(true, false, scancode);
    client->sendKey(false, false, scancode);
}

void type(Client *client, QStringView text)
{
    for (const QChar c : text) {
        // Windows apps take these as keys, not as characters.
        if (c == u'\n' || c == u'\r') {
            tap(client, enter);
        } else if (c == u'\t') {
            tap(client, tab);
        } else {
            client->sendUnicode(true, c.unicode());
            client->sendUnicode(false, c.unicode());
        }
    }
}

// Backspace takes away one character, which is two units outside the BMP.
qsizetype characters(QStringView text)
{
    return std::count_if(text.begin(), text.end(), [](QChar c) { return !c.isLowSurrogate(); });
}

// The scancode of an editing key an input method sends by name, with no
// physical key behind it.
quint32 namedKey(int key)
{
    switch (key) {
    case Qt::Key_Backspace: return backspace;
    case Qt::Key_Return:
    case Qt::Key_Enter: return enter;
    case Qt::Key_Tab: return tab;
    case Qt::Key_Escape: return 0x01;
    case Qt::Key_Delete: return del;
    case Qt::Key_Home: return keymap::rdpScancode(102);
    case Qt::Key_Up: return keymap::rdpScancode(103);
    case Qt::Key_Left: return keymap::rdpScancode(105);
    case Qt::Key_Right: return keymap::rdpScancode(106);
    case Qt::Key_End: return keymap::rdpScancode(107);
    case Qt::Key_Down: return keymap::rdpScancode(108);
    default: return 0;
    }
}

quint32 scancodeOf(const QKeyEvent *event, quint32 evdev)
{
    return evdev ? keymap::rdpScancode(evdev) : namedKey(event->key());
}
}

void Composition::take(Client *client, const QInputMethodEvent *event)
{
    // Text already in the app that the input method takes back lies before
    // the unfinished word, so the word has to go first.
    const int before = std::max(0, -event->replacementStart());
    const QString next = event->commitString() + event->preeditString();
    qsizetype same = 0;
    if (!before) {
        while (same < m_shown.size() && same < next.size() && m_shown[same] == next[same]) {
            ++same;
        }
        if (same > 0 && m_shown[same - 1].isHighSurrogate()) {
            --same;
        }
    }
    for (qsizetype n = characters(QStringView(m_shown).sliced(same)) + before; n > 0; --n) {
        tap(client, backspace);
    }
    type(client, QStringView(next).sliced(same));
    m_shown = event->preeditString();
}

void button(Client *client, Qt::MouseButton button, bool down, QPoint at)
{
    const quint16 press = down ? PTR_FLAGS_DOWN : 0;
    switch (button) {
    case Qt::LeftButton: client->sendMouse(PTR_FLAGS_BUTTON1 | press, at.x(), at.y()); break;
    case Qt::RightButton: client->sendMouse(PTR_FLAGS_BUTTON2 | press, at.x(), at.y()); break;
    case Qt::MiddleButton: client->sendMouse(PTR_FLAGS_BUTTON3 | press, at.x(), at.y()); break;
    case Qt::BackButton: client->sendExtendedMouse(PTR_XFLAGS_BUTTON1 | (down ? PTR_XFLAGS_DOWN : 0), at.x(), at.y()); break;
    case Qt::ForwardButton: client->sendExtendedMouse(PTR_XFLAGS_BUTTON2 | (down ? PTR_XFLAGS_DOWN : 0), at.x(), at.y()); break;
    default: break;
    }
}

void move(Client *client, QPoint at)
{
    client->sendMouse(PTR_FLAGS_MOVE, at.x(), at.y());
}

void wheel(Client *client, QPoint angleDelta, QPoint at, int &pendingX, int &pendingY)
{
    pendingY += angleDelta.y();
    pendingX -= angleDelta.x();
    auto send = [&](int &pending, quint16 axis) {
        while (pending != 0) {
            const int step = std::clamp(pending, -255, 255);
            pending -= step;
            const quint16 flags = axis | quint16(step < 0 ? (PTR_FLAGS_WHEEL_NEGATIVE | ((step + 256) & 0xff)) : step);
            client->sendWheel(flags, at.x(), at.y());
        }
    };
    send(pendingY, PTR_FLAGS_WHEEL);
    send(pendingX, PTR_FLAGS_HWHEEL);
}

void pinch(Client *client, Qt::NativeGestureType type, qreal value, QPoint at, int &pending)
{
    constexpr quint32 leftCtrl = 0x1D;
    switch (type) {
    case Qt::BeginNativeGesture:
        pending = 0;
        client->sendKey(true, false, leftCtrl);
        break;
    case Qt::ZoomNativeGesture: {
        pending += qRound(value * 1200);
        int ignored = 0;
        // Whole notches only, so the app sees the same steps a mouse
        // wheel would give it.
        const int notches = pending / 120 * 120;
        pending -= notches;
        wheel(client, QPoint(0, notches), at, ignored, ignored);
        break;
    }
    case Qt::EndNativeGesture:
        client->sendKey(false, false, leftCtrl);
        break;
    default:
        break;
    }
}

void key(Client *client, const QKeyEvent *event, bool press, QList<quint32> &down)
{
    const quint32 native = event->nativeScanCode();
    const quint32 evdev = native > 8 ? native - 8 : 0;
    if (press) {
        if (evdev == 119) {
            client->sendPause();
            return;
        }
        if (const quint32 scancode = scancodeOf(event, evdev)) {
            client->sendKey(true, event->isAutoRepeat(), scancode);
            if (!down.contains(scancode)) {
                down.append(scancode);
            }
            return;
        }
        for (const QChar c : event->text()) {
            client->sendUnicode(true, c.unicode());
            client->sendUnicode(false, c.unicode());
        }
        return;
    }
    if (event->isAutoRepeat()) {
        return;
    }
    if (const quint32 scancode = scancodeOf(event, evdev)) {
        client->sendKey(false, false, scancode);
        down.removeAll(scancode);
    }
}

void releaseAll(Client *client, QList<quint32> &down)
{
    for (const quint32 scancode : std::as_const(down)) {
        client->sendKey(false, false, scancode);
    }
    down.clear();
}

void chord(Client *client, const QList<quint32> &scancodes)
{
    for (const quint32 s : scancodes) {
        client->sendKey(true, false, s);
    }
    for (auto it = scancodes.crbegin(); it != scancodes.crend(); ++it) {
        client->sendKey(false, false, *it);
    }
}
}
