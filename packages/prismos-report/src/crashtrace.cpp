#include "crashtrace.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QStringList>

#include <cxxabi.h>
#include <cstdlib>

namespace
{
// The writer stops at 32 KiB; anything bigger isn't one of its files.
constexpr qint64 maxFile = 64 * 1024;
constexpr int maxTraces = 3;
constexpr int maxLines = 200;

// Only printable characters: the names come from the program's files.
QString plain(const QByteArray &bytes, int most = 512)
{
    QString text = QString::fromUtf8(bytes.left(most));
    for (QChar &c : text) {
        if (!c.isPrint()) {
            c = QLatin1Char('?');
        }
    }
    return text;
}

QString demangled(const QByteArray &symbol)
{
    int status = 0;
    char *name = abi::__cxa_demangle(symbol.constData(), nullptr, nullptr, &status);
    QString text = status == 0 && name ? plain(QByteArray(name), 1024) : plain(symbol);
    std::free(name);
    return text;
}

QString signalName(int signal)
{
    switch (signal) {
    case 4:
        return QStringLiteral("SIGILL");
    case 6:
        return QStringLiteral("SIGABRT");
    case 7:
        return QStringLiteral("SIGBUS");
    case 8:
        return QStringLiteral("SIGFPE");
    case 11:
        return QStringLiteral("SIGSEGV");
    default:
        return QStringLiteral("signal %1").arg(signal);
    }
}
}

QString CrashTrace::folder()
{
    QString base = qEnvironmentVariable("XDG_STATE_HOME");
    if (base.isEmpty() || !QDir::isAbsolutePath(base)) {
        base = QDir::homePath() + QStringLiteral("/.local/state");
    }
    return base + QStringLiteral("/prismos/crash-traces");
}

QString CrashTrace::format(const QByteArray &data, QString *program, QDateTime *time)
{
    const QList<QByteArray> lines = data.split('\n');
    if (lines.isEmpty() || lines.first() != "prismos-crash-trace\t1") {
        return {};
    }
    QString path;
    QDateTime when;
    int signal = 0;
    QStringList frames;
    QStringList modules;
    for (const QByteArray &line : lines.mid(1, maxLines)) {
        const QList<QByteArray> f = line.split('\t');
        if (f.size() == 2 && f[0] == "program") {
            path = plain(f[1]);
        } else if (f.size() == 2 && f[0] == "signal") {
            signal = f[1].toInt();
        } else if (f.size() == 2 && f[0] == "time") {
            when = QDateTime::fromSecsSinceEpoch(f[1].toLongLong());
        } else if (f[0] == "frame" && f.size() >= 4) {
            // frame, number, library, offset in it[, symbol, offset in it]
            const QString library = QFileInfo(plain(f[2])).fileName();
            const QString at = (QLatin1Char('#') + plain(f[1], 4)).leftJustified(3);
            if (f.size() >= 6 && !f[4].isEmpty()) {
                frames << QStringLiteral("%1 %2+%3 in %4 (%5)").arg(at, demangled(f[4]), plain(f[5]), library, plain(f[3]));
            } else {
                frames << QStringLiteral("%1 %2+%3").arg(at, library, plain(f[3]));
            }
        } else if (f[0] == "module" && f.size() >= 2) {
            modules << QStringLiteral("  %1 %2").arg(plain(f[1]), f.size() >= 3 && !f[2].isEmpty() ? plain(f[2]) : QStringLiteral("(no build id)"));
        }
    }
    if (frames.isEmpty() && path.isEmpty()) {
        return {};
    }
    if (program) {
        *program = QFileInfo(path).fileName();
    }
    if (time) {
        *time = when;
    }
    QString text = QStringLiteral("Where %1 stopped (%2, %3)\n")
                       .arg(QFileInfo(path).fileName(), signalName(signal), when.toString(QStringLiteral("yyyy-MM-dd HH:mm:ss")));
    text += QStringLiteral("The functions it was in when it crashed, newest first. Nothing from its memory is included.\n");
    text += frames.join(QLatin1Char('\n'));
    if (!modules.isEmpty()) {
        text += QStringLiteral("\nLibraries and their build ids:\n") + modules.join(QLatin1Char('\n'));
    }
    return text;
}

QString CrashTrace::collect(const QString &dir, const QDateTime &since, const QDateTime &until, const Part &part, QString *program, QDateTime *time)
{
    QStringList traces;
    const auto files = QDir(dir).entryInfoList({QStringLiteral("*.trace")}, QDir::Files, QDir::Time);
    for (const QFileInfo &info : files) {
        if (traces.size() >= maxTraces) {
            break;
        }
        if (info.isSymLink() || info.size() > maxFile) {
            continue;
        }
        QFile file(info.filePath());
        if (!file.open(QIODevice::ReadOnly)) {
            continue;
        }
        QString name;
        QDateTime when;
        const QString text = format(file.read(maxFile), &name, &when);
        if (text.isEmpty() || !when.isValid() || when < since.addSecs(-60) || when > until.addSecs(60)) {
            continue;
        }
        // By the part the program belongs to, so a desktop crash never
        // turns up in a Calendar report, which only borrows its logs.
        if (!part.programs.isEmpty() && Parts::byProgram(name).id != part.id) {
            continue;
        }
        if (traces.isEmpty()) {
            *program = name;
            *time = when;
        }
        traces << text;
    }
    return traces.join(QStringLiteral("\n\n"));
}
