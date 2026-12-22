// prismos-text: a sentence in the person's language, for the scripts and
// services that have no QML to load PrismOS.UI.
//
//     prismos-text "Drivers installed"
//     prismos-text "%1 is ready to print" "$printer"
//
// The translations are the ones every Prism OS package installs, in the
// "Scripts" context, which tools/i18n.py fills from each say "..." it finds
// in a package's scripts. A sentence nobody has translated prints as it is.

#include "uilanguage.h"

#include <QCoreApplication>
#include <QTranslator>

#include <cstdio>

int main(int argc, char *argv[])
{
    if (argc < 2) {
        std::fputs("usage: prismos-text SENTENCE [VALUE...]\n", stderr);
        return 2;
    }
    // Read as bytes: under LC_ALL=C Qt would make question marks of a name.
    const QByteArray sentence(argv[1]);
    QString text = QString::fromUtf8(sentence);

    const QDir dir(UiLanguage::directory());
    bool found = false;
    for (const QString &code : UiLanguage::codes(UiLanguage::chosen())) {
        const auto files = dir.entryList({QStringLiteral("*_") + code + QStringLiteral(".qm")}, QDir::Files);
        for (const QString &file : files) {
            QTranslator translator;
            if (!translator.load(dir.filePath(file)))
                continue;
            const QString translated = translator.translate("Scripts", sentence.constData());
            if (!translated.isEmpty()) {
                text = translated;
                found = true;
                break;
            }
        }
        if (found)
            break;
    }

    // In one pass, so a value with %1 in it stays as it is.
    QString out;
    for (qsizetype i = 0; i < text.size(); ++i) {
        const int digit = text.at(i) == QLatin1Char('%') && i + 1 < text.size() ? text.at(i + 1).unicode() - '0' : 0;
        if (digit >= 1 && digit <= 9 && digit + 1 < argc) {
            out += QString::fromUtf8(argv[digit + 1]);
            ++i;
        } else {
            out += text.at(i);
        }
    }
    std::fputs(out.toUtf8().constData(), stdout);
    std::fputc('\n', stdout);
    return 0;
}
