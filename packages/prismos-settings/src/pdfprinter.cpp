#include "pdfprinter.h"

#include <QDir>
#include <QFile>
#include <QRegularExpression>

namespace PdfPrinter
{
namespace
{
const QString scheme = QStringLiteral("cups-pdf:/");
}

bool isPdf(const QString &uri)
{
    return uri.startsWith(scheme);
}

QString folder(const QString &uri, const QString &home, const QString &user, const QString &configFolder)
{
    if (!isPdf(uri)) {
        return {};
    }
    const QString instance = uri.mid(scheme.size());
    if (instance.contains(QLatin1Char('/'))) {
        return {};
    }
    // What cups-pdf is built with, for a file that sets no Out.
    QString out = QStringLiteral("/var/spool/cups-pdf/${USER}");
    QFile file(configFolder + (instance.isEmpty() ? QStringLiteral("/cups-pdf.conf") : QStringLiteral("/cups-pdf-%1.conf").arg(instance)));
    if (file.exists()) {
        if (!file.open(QIODevice::ReadOnly)) {
            return {};
        }
        // A key in any case, then the rest of the line; the last one wins.
        static const QRegularExpression setting(QStringLiteral("^\\s*Out\\s+([^\\r\\n]+)"), QRegularExpression::CaseInsensitiveOption);
        while (!file.atEnd()) {
            const auto match = setting.match(QString::fromUtf8(file.readLine()));
            if (match.hasMatch()) {
                out = match.captured(1);
            }
        }
    }
    out.replace(QLatin1String("${HOME}"), home).replace(QLatin1String("${USER}"), user);
    return out.startsWith(QLatin1Char('/')) ? QDir::cleanPath(out) : QString();
}
}
