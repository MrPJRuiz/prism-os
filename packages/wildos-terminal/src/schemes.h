#pragma once

#include <QColor>
#include <QList>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

// The colour schemes Terminal ships, read from the same Konsole format
// files the terminal widget draws with, so the previews in Settings show
// exactly the colours a tab will use.
struct Scheme {
    QString id;
    QString name;
    QString path;
    QColor background;
    QColor foreground;
    QColor foregroundBold;
    QList<QColor> colours; // 0-7 normal, 8-15 bright
};

namespace Schemes
{
QString directory();
const QList<Scheme> &all();
const Scheme &find(const QString &id);
QVariantMap toVariant(const Scheme &scheme);
QVariantList toVariant();
// The scheme with colours of the user's own in place of its text,
// background and prompt colours; an invalid colour leaves the scheme's. The
// terminal widget only takes colours from a file, so the result is written
// to one.
Scheme customised(const Scheme &scheme, const QColor &text, const QColor &background, const QColor &prompt);
// Deletes the files of earlier choices, all but `keep`.
void removeCustomised(const QString &keep);
}
