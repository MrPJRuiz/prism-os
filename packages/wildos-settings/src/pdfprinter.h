#pragma once

#include <QString>

// Where a cups-pdf printer (Debian's printer-driver-cups-pdf) puts its files.
namespace PdfPrinter
{
// Whether a queue's device URI is cups-pdf's.
bool isPdf(const QString &uri);

// The folder for the person signed in, worked out the way cups-pdf 3.0 does:
// Out from the file its URI names, cups-pdf:/ reading cups-pdf.conf and
// cups-pdf:/NAME reading cups-pdf-NAME.conf. Empty when that can't be known.
QString folder(const QString &uri, const QString &home, const QString &user, const QString &configFolder = QStringLiteral("/etc/cups"));
}
