#pragma once

#include <QCoreApplication>
#include <QLocale>
#include <QTranslator>

// The service and the two plugins' own worker programs don't load WildOS.UI,
// which brings every app its translations, so they load these themselves. An
// app that did load it has them already.
inline void loadTranslations()
{
    static const bool once = [] {
        auto *app = QCoreApplication::instance();
        if (!app || app->property("wildosTranslationsLoaded").toBool())
            return false;
        // No parent: a worker can be a thread of an app, not a program.
        auto *translator = new QTranslator;
        if (translator->load(QLocale(), QStringLiteral("wildos-link"), QStringLiteral("_"), QStringLiteral("/usr/share/wildos/translations"))
            && QCoreApplication::installTranslator(translator))
            return true;
        delete translator;
        return false;
    }();
    Q_UNUSED(once)
}
