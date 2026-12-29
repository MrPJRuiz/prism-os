/*
    SPDX-FileCopyrightText: 2026 Prism OS Developers <dev@prismos.io>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include <main.h>
#include <plugin.h>

#include "lidtouchpad.h"

class KWIN_EXPORT LidTouchpadFactory : public KWin::PluginFactory
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID PluginFactory_iid FILE "metadata.json")
    Q_INTERFACES(KWin::PluginFactory)

public:
    std::unique_ptr<KWin::Plugin> create() const override
    {
        return std::make_unique<PrismOS::LidTouchpad>();
    }
};

#include "main.moc"
