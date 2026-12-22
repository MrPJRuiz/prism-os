#pragma once

// LibreOffice picks its menu language from LC_ALL, LC_MESSAGES or LANG and
// never reads LANGUAGE, which is the only thing the display language in
// Settings > Time and language sets. LANG is the regional format, so with a
// Portuguese display language and a UK format Write opened in English even
// with the Portuguese language pack installed. This hands LibreOffice the
// display language as LC_MESSAGES.
//
// Only a locale glibc has generated is used: soffice calls
// setlocale(LC_ALL, ""), which fails as a whole on one unknown category and
// leaves it in the C locale, where file names with accents break.

#include "languagepack.h"

#include <QLocale>
#include <QString>
#include <QStringList>

#include <cstdlib>
#include <locale.h>

namespace UiLanguage
{

// "pt_BR.UTF-8" and "pt_BR" are the same language.
inline QString bare(const char *value)
{
    return QString::fromLocal8Bit(value ? value : "").section(QLatin1Char('.'), 0, 0).section(QLatin1Char('@'), 0, 0);
}

inline bool generated(const QString &name)
{
    locale_t locale = newlocale(LC_MESSAGES_MASK, name.toLocal8Bit().constData(), static_cast<locale_t>(nullptr));
    if (!locale) {
        return false;
    }
    freelocale(locale);
    return true;
}

inline void follow()
{
    const char *all = std::getenv("LC_ALL");
    if (all && *all) {
        return;
    }
    QString wanted;
    const QStringList list = QString::fromLocal8Bit(std::getenv("LANGUAGE")).split(QLatin1Char(':'), Qt::SkipEmptyParts);
    for (const QString &entry : list) {
        if (entry.contains(QLatin1Char('@'))) {
            return;
        }
        const QString code = entry.section(QLatin1Char('.'), 0, 0);
        if (!code.isEmpty() && code != QLatin1String("C") && code != QLatin1String("POSIX")) {
            wanted = code;
            break;
        }
    }
    const char *messages = std::getenv("LC_MESSAGES");
    const QString current = bare(messages && *messages ? messages : std::getenv("LANG"));
    // LibreOffice has Filipino as Tagalog, its older name. LANGUAGE keeps
    // the start screen in Filipino, which Prism OS calls fil.
    const QString named = wanted.isEmpty() ? current : wanted;
    if (named == QLatin1String("fil") || named == QLatin1String("fil_PH")) {
        setenv("LANGUAGE", named.toLocal8Bit().constData(), 0);
        wanted = QStringLiteral("tl_PH");
    }
    if (wanted.isEmpty()) {
        return;
    }

    const bool territory = wanted.contains(QLatin1Char('_'));
    if (current == wanted || (!territory && current.section(QLatin1Char('_'), 0, 0) == wanted)) {
        return;
    }

    // A language without a territory, as fr or uk, takes its home one:
    // pt is Portugal's Portuguese, which Qt alone would make Brazil's.
    // The service that fetches language packs makes the locale its table
    // names.
    QStringList candidates;
    if (territory) {
        candidates << wanted;
    } else {
        const LanguagePack::Row row = LanguagePack::find(wanted);
        if (!row.locale.isEmpty()) {
            candidates << row.locale.section(QLatin1Char('.'), 0, 0);
        }
        candidates << wanted + QLatin1Char('_') + wanted.toUpper() << QLocale(wanted).name();
    }
    for (const QString &candidate : std::as_const(candidates)) {
        const QString name = candidate + QStringLiteral(".UTF-8");
        if (generated(name)) {
            setenv("LC_MESSAGES", name.toLocal8Bit().constData(), 1);
            return;
        }
    }
}

}
