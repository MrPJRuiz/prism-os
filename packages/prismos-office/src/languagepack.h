#pragma once

// The LibreOffice language pack for the display language. Prism OS ships
// English; libexec/office-language, as root, fetches the others for the
// languages people here use. This finds out whether this person's is in yet
// and asks for it when it isn't, so nobody types a password for it.

#include <QFile>
#include <QFileInfo>
#include <QString>
#include <QStringList>

#include <cstdlib>
#include <cstring>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

namespace LanguagePack
{

struct Row {
    QString code;
    // The locale LibreOffice takes the language from, as pt_PT.UTF-8.
    QString locale;
    // LibreOffice's own name for it, as pt-BR.
    QString tag;
};

inline QString path(const char *variable, const char *fallback)
{
    const char *value = std::getenv(variable);
    return QString::fromLocal8Bit(value && *value ? value : fallback);
}

// The display language as the service names it: the first of LANGUAGE, or
// else the locale's. "de", "pt_BR" or "de_AT"; empty for English's own C.
inline QString display()
{
    for (const char *variable : {"LANGUAGE", "LC_ALL", "LC_MESSAGES", "LANG"}) {
        const char *value = std::getenv(variable);
        if (!value || !*value) {
            continue;
        }
        const QString code = QString::fromLocal8Bit(value).section(QLatin1Char(':'), 0, 0).section(QLatin1Char('.'), 0, 0).section(QLatin1Char('@'), 0, 0);
        return code == QLatin1String("C") || code == QLatin1String("POSIX") ? QString() : code;
    }
    return {};
}

// The language's row in tools/gen-languages.py's table: its own country's,
// or the language's. Empty for a language LibreOffice doesn't have.
inline Row find(const QString &code)
{
    QFile table(path("PRISMOS_OFFICE_LANGUAGES", "/usr/share/prismos-office/languages.tsv"));
    if (code.isEmpty() || !table.open(QIODevice::ReadOnly)) {
        return {};
    }
    const QString bare = code.section(QLatin1Char('_'), 0, 0);
    Row fallback;
    while (!table.atEnd()) {
        const QStringList cells = QString::fromUtf8(table.readLine()).split(QLatin1Char('\t'));
        if (cells.size() < 4) {
            continue;
        }
        const Row row{cells.at(0), cells.at(1), cells.at(2)};
        if (row.code == code) {
            return row;
        }
        if (row.code == bare) {
            fallback = row;
        }
    }
    return fallback;
}

inline bool installed(const Row &row)
{
    return QFileInfo::exists(path("PRISMOS_OFFICE_REGISTRY", "/usr/lib/libreoffice/share/registry") + QStringLiteral("/Langpack-") + row.tag + QStringLiteral(".xcd"));
}

// Has the service look at once instead of at its next quarter of an hour.
// Connecting is the whole request. False when there is no service to ask,
// as in the session from the USB stick.
inline bool ask()
{
    const QByteArray name = path("PRISMOS_OFFICE_LANGUAGE_SOCKET", "/run/prismos-office-language.sock").toLocal8Bit();
    sockaddr_un address{};
    if (name.size() >= qsizetype(sizeof address.sun_path)) {
        return false;
    }
    address.sun_family = AF_UNIX;
    std::memcpy(address.sun_path, name.constData(), size_t(name.size()));
    const int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0);
    if (fd < 0) {
        return false;
    }
    const bool asked = connect(fd, reinterpret_cast<const sockaddr *>(&address), sizeof address) == 0;
    close(fd);
    return asked;
}

// What the service says about a language still on its way: "getting",
// "waiting" (offline, or the download failed) or nothing.
inline QString progress(const QString &code)
{
    QFile file(path("PRISMOS_OFFICE_LANGUAGE_RUN", "/run/prismos-office-language") + QLatin1Char('/') + code);
    return file.open(QIODevice::ReadOnly) ? QString::fromLatin1(file.read(32)).trimmed() : QString();
}

// The service had this language in before, so someone removed the pack.
inline bool finished(const QString &code)
{
    return QFileInfo::exists(path("PRISMOS_OFFICE_LANGUAGE_STATE", "/var/lib/prismos/office-language") + QLatin1Char('/') + code);
}

}
