/*
    SPDX-FileCopyrightText: 2026 Wild OS Developers <dev@wildos.io>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "numlock.h"
#include "memory.h"

#include <input.h>
#include <keyboard_input.h>
#include <main.h>
#include <xkb.h>

#include <KConfigGroup>
#include <KSharedConfig>

#include <QFile>
#include <QStandardPaths>

namespace PrismOS
{

NumLock::NumLock()
    : m_path(QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation) + QStringLiteral("/prismos/numlock"))
{
    KWin::KeyboardInputRedirection *keyboard = KWin::input()->keyboard();
    restore();
    m_on = keyboard->xkb()->leds().testFlag(KWin::LED::NumLock);
    connect(keyboard, &KWin::KeyboardInputRedirection::ledsChanged, this, &NumLock::ledsChanged);
}

void NumLock::restore()
{
    // KWin's own config, so the setting read is the one KWin itself obeys.
    const KConfigGroup group = KWin::kwinApp()->inputConfig()->group(QStringLiteral("Keyboard"));
    const int setting = group.readEntry("NumLock", int(NumLockMemory::AsItWas));
    QString chassis;
    QFile file(QStringLiteral("/sys/class/dmi/id/chassis_type"));
    if (file.open(QIODevice::ReadOnly)) {
        chassis = QString::fromLatin1(file.read(8));
    }
    const std::optional<bool> on = NumLockMemory::atStart(setting, NumLockMemory::read(m_path), chassis);
    if (!on) {
        return;
    }

    KWin::Xkb *xkb = KWin::input()->keyboard()->xkb();
    xkb_keymap *keymap = xkb->keymap();
    xkb_state *state = xkb->state();
    if (!keymap || !state) {
        return;
    }
    const xkb_mod_index_t num = xkb_keymap_mod_get_index(keymap, XKB_MOD_NAME_NUM);
    if (num == XKB_MOD_INVALID) {
        return;
    }
    const xkb_mod_mask_t mask = xkb_mod_mask_t(1) << num;
    xkb_mod_mask_t locked = xkb_state_serialize_mods(state, XKB_STATE_MODS_LOCKED);
    locked = *on ? (locked | mask) : (locked & ~mask);
    // KWin's public path for a whole modifier state: it updates the lights
    // on every keyboard and tells the focused app, as a key press would.
    xkb->updateModifiers(xkb_state_serialize_mods(state, XKB_STATE_MODS_DEPRESSED),
                         xkb_state_serialize_mods(state, XKB_STATE_MODS_LATCHED),
                         locked,
                         xkb_state_serialize_layout(state, XKB_STATE_LAYOUT_EFFECTIVE));
}

void NumLock::ledsChanged(KWin::LEDs leds)
{
    const bool on = leds.testFlag(KWin::LED::NumLock);
    if (on == m_on) {
        return;
    }
    m_on = on;
    // Kept whatever the setting, so switching to "As it was" starts from
    // how the key is now.
    NumLockMemory::write(m_path, on);
}

}
