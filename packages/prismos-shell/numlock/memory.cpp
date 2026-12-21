/*
    SPDX-FileCopyrightText: 2026 Wild OS Developers <dev@wildos.io>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "memory.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>

namespace PrismOS::NumLockMemory
{

std::optional<bool> read(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return std::nullopt;
    }
    const QByteArray value = file.read(16).trimmed();
    if (value == "on") {
        return true;
    }
    if (value == "off") {
        return false;
    }
    return std::nullopt;
}

bool write(const QString &path, bool on)
{
    if (!QDir().mkpath(QFileInfo(path).absolutePath())) {
        return false;
    }
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly)) {
        return false;
    }
    file.write(on ? "on\n" : "off\n");
    return file.commit();
}

bool defaultFor(const QString &chassisType)
{
    // A desktop keyboard has a number pad of its own and Windows desktops
    // start with it on. A laptop's often shares the letter keys, where Num
    // Lock on would type digits for letters, so laptops, tablets and
    // anything the firmware does not name start with it off.
    bool known = false;
    const int type = chassisType.trimmed().toInt(&known);
    if (!known) {
        return false;
    }
    switch (type) {
    case 3: // Desktop
    case 4: // Low profile desktop
    case 5: // Pizza box
    case 6: // Mini tower
    case 7: // Tower
    case 13: // All in one
    case 15: // Space saving
    case 16: // Lunch box
    case 24: // Sealed case PC
    case 35: // Mini PC
    case 36: // Stick PC
        return true;
    default:
        return false;
    }
}

std::optional<bool> atStart(int setting, std::optional<bool> remembered, const QString &chassisType)
{
    if (setting != AsItWas) {
        return std::nullopt;
    }
    if (remembered) {
        return remembered;
    }
    return defaultFor(chassisType);
}

}
