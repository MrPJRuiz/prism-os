#include "printout.h"
#include "printdialog.h"

#include <QFont>
#include <QFontMetricsF>
#include <QPrinter>
#include <QStringList>
#include <QTextDocument>
#include <QTextOption>

namespace
{
// Smaller is hard to read on paper; larger only spends more of it.
constexpr qreal smallest = 7.0;
constexpr qreal largest = 10.0;
// PrintDialog::printDocument keeps 2 cm clear on each side.
constexpr qreal sideMargins = 2 * 2 / 2.54 * 72;
}

bool printTerminalText(const QString &text, const QFont &font, int columns, QPrinter *printer)
{
    int widest = 0;
    for (const QString &line : text.split(QLatin1Char('\n'))) {
        widest = std::max(widest, int(line.size()));
    }
    const int across = std::max(1, columns > 0 ? std::min(columns, widest) : widest);

    QFont paper(font);
    paper.setStyleHint(QFont::Monospace);
    paper.setFixedPitch(true);
    paper.setPointSizeF(largest);
    const qreal dpi = printer->logicalDpiX();
    const qreal advance = QFontMetricsF(paper, printer).horizontalAdvance(QLatin1Char('M')) * 72 / dpi / largest;
    const qreal room = printer->pageLayout().paintRect(QPageLayout::Point).width() - sideMargins;
    if (advance > 0 && room > 0) {
        paper.setPointSizeF(std::clamp(room / (across * advance), smallest, largest));
    }

    QTextDocument document;
    document.setDefaultFont(paper);
    QTextOption option = document.defaultTextOption();
    option.setWrapMode(QTextOption::WrapAtWordBoundaryOrAnywhere);
    document.setDefaultTextOption(option);
    document.setPlainText(text);
    return PrintDialog::printDocument(&document, printer);
}
