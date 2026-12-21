// Loads the translations every Prism OS package installs into
// /usr/share/prismos/translations as <package>_<language>.qm, for the
// language chosen in Settings. Every Prism OS app, the taskbar and Start
// import PrismOS.UI, so loading them here covers all of them without each
// app's main() having to do it.

#include <QCoreApplication>
#include <QDir>
#include <QLocale>
#include <QSet>
#include <QTranslator>

namespace {

constexpr auto kDir = "/usr/share/prismos/translations";

void loadPrismOSTranslations()
{
    auto *app = QCoreApplication::instance();
    if (!app || app->property("prismosTranslationsLoaded").toBool())
        return;
    app->setProperty("prismosTranslationsLoaded", true);

    // The display language (LANGUAGE, from Settings) can differ from the
    // regional format (LANG), so this goes by uiLanguages, not language().
    const QLocale locale;
    const QStringList languages = locale.uiLanguages();
    if (languages.isEmpty() || languages.first() == QLatin1String("C"))
        return;

    // Prism's US catalog covers the shared shell and individual applications.
    // Do not use an English fallback for other explicitly selected locales.
    if (languages.first().startsWith(QLatin1String("en"))) {
        const QLocale english(languages.first());
        if (english.territory() == QLocale::UnitedStates) {
            // The QML loader may import this plugin on a worker thread.
            // Keep the catalog alive without parenting across threads.
            static QTranslator us;
            if (us.load(QStringLiteral("prismos-ui_en_US.qm"), QString::fromLatin1(kDir)))
                QCoreApplication::installTranslator(&us);
        }
        return;
    }

    QSet<QString> packages;
    const auto files = QDir(QString::fromLatin1(kDir)).entryList({QStringLiteral("*.qm")}, QDir::Files);
    for (const QString &file : files) {
        const int cut = file.indexOf(QLatin1Char('_'));
        if (cut > 0)
            packages.insert(file.left(cut));
    }
    for (const QString &package : std::as_const(packages)) {
        auto *translator = new QTranslator(app);
        // Tries fr_CA, then fr, in the order the session's languages are listed.
        if (translator->load(locale, package, QStringLiteral("_"), QString::fromLatin1(kDir)))
            QCoreApplication::installTranslator(translator);
        else
            delete translator;
    }
}

}

// Runs when the plugin is loaded, which is after the application object
// exists and before any of the app's QML is created.
Q_COREAPP_STARTUP_FUNCTION(loadPrismOSTranslations)
