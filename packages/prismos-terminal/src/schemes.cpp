#include "schemes.h"

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>

namespace
{
// Prism OS first: it is the default and leads the list in Settings.
const QStringList order = {
    QStringLiteral("PrismOS"), QStringLiteral("Homebrew"), QStringLiteral("Campbell"),
    QStringLiteral("OneHalfDark"), QStringLiteral("SolarizedDark"), QStringLiteral("OneHalfLight"),
};

QColor readColour(QSettings &file, const QString &group, const QColor &fallback)
{
    const QStringList parts = file.value(group + QStringLiteral("/Color")).toStringList();
    if (parts.size() < 3) {
        return fallback;
    }
    return QColor(parts[0].toInt(), parts[1].toInt(), parts[2].toInt());
}

const QString customPrefix = QStringLiteral("Custom-");

// Not the cache: Remote draws with this file too, and it must not go when
// caches are cleaned.
QString customDirectory()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/prismos-terminal");
}

QByteArray toFile(const Scheme &s)
{
    QString out;
    auto add = [&out](const QString &group, const QColor &c, bool bold = false) {
        out += QStringLiteral("[%1]\n%2Color=%3,%4,%5\n\n").arg(group, bold ? QStringLiteral("Bold=true\n") : QString()).arg(c.red()).arg(c.green()).arg(c.blue());
    };
    add(QStringLiteral("Background"), s.background);
    add(QStringLiteral("BackgroundIntense"), s.background);
    add(QStringLiteral("Foreground"), s.foreground);
    add(QStringLiteral("ForegroundIntense"), s.foregroundBold, true);
    for (int i = 0; i < 16; ++i) {
        add(QStringLiteral("Color%1%2").arg(i % 8).arg(i >= 8 ? QStringLiteral("Intense") : QString()), s.colours[i]);
    }
    out += QStringLiteral("[General]\nDescription=%1\nOpacity=1\n").arg(s.name);
    return out.toUtf8();
}

QList<Scheme> load()
{
    QList<Scheme> list;
    const QDir dir(Schemes::directory());
    const QStringList files = dir.entryList({QStringLiteral("*.colorscheme")}, QDir::Files, QDir::Name);
    for (const QString &name : files) {
        Scheme s;
        s.path = dir.absoluteFilePath(name);
        s.id = QFileInfo(name).completeBaseName();
        QSettings file(s.path, QSettings::IniFormat);
        // QSettings files the keys of an INI [General] group at the top level.
        s.name = file.value(QStringLiteral("Description"), s.id).toString();
        s.background = readColour(file, QStringLiteral("Background"), Qt::black);
        s.foreground = readColour(file, QStringLiteral("Foreground"), Qt::white);
        s.foregroundBold = readColour(file, QStringLiteral("ForegroundIntense"), s.foreground);
        for (int i = 0; i < 16; ++i) {
            const QString group = QStringLiteral("Color%1%2").arg(i % 8).arg(i >= 8 ? QStringLiteral("Intense") : QString());
            s.colours.append(readColour(file, group, s.foreground));
        }
        list.append(s);
    }
    std::stable_sort(list.begin(), list.end(), [](const Scheme &a, const Scheme &b) {
        const int ia = order.indexOf(a.id);
        const int ib = order.indexOf(b.id);
        return (ia < 0 ? 1000 : ia) < (ib < 0 ? 1000 : ib);
    });
    if (list.isEmpty()) {
        Scheme fallback;
        fallback.id = QStringLiteral("PrismOS");
        fallback.name = QStringLiteral("Prism OS");
        fallback.background = QColor(27, 29, 33);
        fallback.foreground = QColor(238, 241, 248);
        fallback.foregroundBold = fallback.foreground;
        for (int i = 0; i < 16; ++i) {
            fallback.colours.append(fallback.foreground);
        }
        list.append(fallback);
    }
    return list;
}
}

QString Schemes::directory()
{
    // A build run from its tree uses the schemes beside the sources.
    const QString installed = QStringLiteral(PRISMOS_TERMINAL_DATADIR "/schemes");
    if (QFileInfo::exists(installed)) {
        return installed;
    }
    return QStringLiteral(PRISMOS_TERMINAL_SOURCEDIR "/schemes");
}

const QList<Scheme> &Schemes::all()
{
    static const QList<Scheme> list = load();
    return list;
}

const Scheme &Schemes::find(const QString &id)
{
    for (const Scheme &s : all()) {
        if (s.id == id) {
            return s;
        }
    }
    return all().first();
}

QVariantMap Schemes::toVariant(const Scheme &s)
{
    QVariantList colours;
    for (const QColor &c : s.colours) {
        colours.append(c);
    }
    return QVariantMap{
        {QStringLiteral("id"), s.id},
        {QStringLiteral("name"), s.name},
        {QStringLiteral("background"), s.background},
        {QStringLiteral("foreground"), s.foreground},
        {QStringLiteral("foregroundBold"), s.foregroundBold},
        {QStringLiteral("colours"), colours},
    };
}

QVariantList Schemes::toVariant()
{
    QVariantList out;
    for (const Scheme &s : all()) {
        out.append(toVariant(s));
    }
    return out;
}

Scheme Schemes::customised(const Scheme &scheme, const QColor &text, const QColor &background, const QColor &prompt)
{
    if (!text.isValid() && !background.isValid() && !prompt.isValid()) {
        return scheme;
    }
    Scheme s = scheme;
    if (text.isValid()) {
        s.foreground = text;
        s.foregroundBold = text;
    }
    if (background.isValid()) {
        s.background = background;
    }
    if (prompt.isValid()) {
        // Bash's prompt is bold green, which is bright green while bold text
        // is shown in bright colours and plain green when it is not.
        s.colours[2] = prompt;
        s.colours[10] = prompt;
    }
    // The widget remembers a scheme by its file name and never reads that
    // name again, so every set of colours has a name of its own.
    auto part = [](const QColor &c) {
        return c.isValid() ? c.name().mid(1) : QStringLiteral("0");
    };
    const QString path = customDirectory() + QLatin1Char('/') + customPrefix
        + QStringList{scheme.id, part(text), part(background), part(prompt)}.join(QLatin1Char('-')) + QStringLiteral(".colorscheme");
    const QByteArray data = toFile(s);
    QFile old(path);
    if (!old.open(QIODevice::ReadOnly) || old.readAll() != data) {
        QDir().mkpath(customDirectory());
        QSaveFile file(path);
        if (!file.open(QIODevice::WriteOnly) || file.write(data) != data.size() || !file.commit()) {
            return scheme;
        }
    }
    s.path = path;
    return s;
}

void Schemes::removeCustomised(const QString &keep)
{
    const QDir dir(customDirectory());
    const QFileInfoList files = dir.entryInfoList({customPrefix + QStringLiteral("*.colorscheme")}, QDir::Files);
    for (const QFileInfo &file : files) {
        if (file.absoluteFilePath() != keep) {
            QFile::remove(file.absoluteFilePath());
        }
    }
}
