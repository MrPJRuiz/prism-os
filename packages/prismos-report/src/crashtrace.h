#pragma once

#include "parts.h"

#include <QByteArray>
#include <QDateTime>
#include <QString>

// The traces Prism OS's KCrash writes when a program crashes
// (build/patches/kcrash): the functions it stopped in, by library, offset
// and exported name, and each library's build id. Nothing from the
// program's memory is in them. They stay on the PC in
// $XDG_STATE_HOME/prismos/crash-traces until a report shows them.
namespace CrashTrace
{
QString folder();
// One trace as the report shows it, or empty when `data` isn't one.
QString format(const QByteArray &data, QString *program = nullptr, QDateTime *time = nullptr);
// The newest few traces in `dir` from the part's programs in the window,
// one after the other.
QString collect(const QString &dir, const QDateTime &since, const QDateTime &until, const Part &part, QString *program, QDateTime *time);
}
