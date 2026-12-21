#pragma once

#include <QString>

class QFont;
class QPrinter;

// Puts terminal text on paper in the terminal's own monospace font, sized
// so a line as wide as the terminal fits across the page where it can.
// Longer lines wrap rather than run off the edge. Draws the pages the
// printer's page ranges ask for, as PrintDialog expects.
bool printTerminalText(const QString &text, const QFont &font, int columns, QPrinter *printer);
