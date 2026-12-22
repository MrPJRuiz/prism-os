#pragma once

// The regional long date with its weekday, its year or its day taken out:
// "9 November", "November 9", "9 de noviembre", "11月9日". Each language puts
// its own words and marks between the parts ("de", "г.", "年"), and the ones
// that belong to the part taken out have to go with it.
//
// PrismOS.UI's RegionFormat singleton uses this for QML. Prism OS's C++ apps
// cannot link a QML plugin, so each one that writes such dates carries a
// copy of this file. packages/prismos-ui/src/longdate.h is the one to edit;
// tools/check-deps.sh fails if a copy differs from it.

#include <QList>
#include <QLocale>
#include <QString>

namespace LongDate
{

enum Part { Weekday = 1, Year = 2, Day = 4 };

struct Piece {
    int part = 0; // 0 for the words between, -1 for a month
    QString text;
};

inline QList<Piece> pieces(const QString &format)
{
    QList<Piece> out;
    bool quoted = false;
    for (qsizetype i = 0; i < format.size(); ++i) {
        const QChar c = format.at(i);
        if (c == QLatin1Char('\'')) {
            quoted = !quoted;
        }
        if (!quoted && (c == QLatin1Char('d') || c == QLatin1Char('M') || c == QLatin1Char('y'))) {
            qsizetype n = 1;
            while (i + n < format.size() && format.at(i + n) == c) {
                ++n;
            }
            const int part = c == QLatin1Char('M') ? -1 : c == QLatin1Char('y') ? Year : n > 2 ? Weekday : Day;
            out.append({part, format.mid(i, n)});
            i += n - 1;
        } else if (!out.isEmpty() && out.last().part == 0) {
            out.last().text += c;
        } else {
            out.append({0, QString(c)});
        }
    }
    return out;
}

inline bool isGap(QChar c)
{
    return c.isSpace() || c == QLatin1Char(',') || c == QChar(0x060c) || c == QChar(0x3001);
}

inline QString withoutEndGap(QString text)
{
    while (!text.isEmpty() && isGap(text.back())) {
        text.chop(1);
    }
    return text;
}

// The format without the parts named, such as LongDate::Weekday | LongDate::Year.
inline QString without(const QString &format, int parts)
{
    QList<Piece> list = pieces(format);
    for (qsizetype i = 0; i < list.size(); ++i) {
        if (list.at(i).part <= 0 || !(list.at(i).part & parts)) {
            continue;
        }
        const bool before = i > 0 && list.at(i - 1).part == 0;
        const bool after = i + 1 < list.size() && list.at(i + 1).part == 0;
        const bool first = i == 0 || (before && i == 1);
        const bool last = i + 1 == list.size() || (after && i + 2 == list.size());
        if (first) {
            // "dddd 'den' d", "y 'm'. MMMM", "d 'de' MMMM": the words up to
            // the next part.
            list.remove(0, i + (after ? 2 : 1));
        } else if (last) {
            // "MMMM 'de' y" loses its "de". What stands before a day or a
            // weekday ends the part before it, as in "d日dddd", and stays.
            const bool year = list.at(i).part == Year;
            list.remove(i, list.size() - i);
            if (before) {
                list.last().text = year ? QString() : withoutEndGap(list.last().text);
            }
        } else if (after && withoutEndGap(list.at(i + 1).text).isEmpty() == false) {
            // "dddd, y. 'gada' d. MMMM"
            list.remove(i, 2);
        } else if (before) {
            // "d MMMM y dddd", and "MMMM d, y" without its day.
            list.remove(i - 1, 2);
        } else {
            list.remove(i);
        }
        i = -1;
    }
    QString out;
    for (const Piece &piece : std::as_const(list)) {
        out += piece.text;
    }
    return out.trimmed();
}

// Qt writes UK dates as "Monday, 9 November 2026"; Prism OS has no comma.
inline QString format(const QLocale &region, int leaveOut = 0)
{
    QString out = without(region.dateFormat(QLocale::LongFormat), leaveOut);
    if (out.startsWith(QLatin1String("dddd, d MMMM"))) {
        out.remove(4, 1);
    }
    return out;
}

}
