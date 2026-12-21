#pragma once

// The Print dialog of Prism OS's own apps, laid out as Windows 11's: the
// choices down the left (printer, copies, orientation, pages, colour, paper,
// two-sided) and a live picture of the pages on the right, with arrows to
// step through them.
//
// Qt's stock QPrintDialog only fills in a QPrinter and so can't show what
// will come out; this one asks the app to draw. It is used like Qt's
// QPrintPreviewDialog: the app connects paintRequested to the code that
// draws its pages, runs exec(), and on Accepted draws once more onto its own
// printer. That code draws only the pages in printer->pageRanges() (all of
// them when it is empty), as QTextDocument::print does, so the preview
// shows just the pages that will print.
//
// One copy of this file and printdialog.cpp lives in each app that prints;
// packages/prismos-ui/src holds the masters and tools/check-deps.sh keeps the
// copies the same.

#include <QDialog>
#include <QList>
#include <QPageRanges>
#include <QPageSize>
#include <QPrinter>

class QComboBox;
class QLabel;
class QLineEdit;
class QPrintPreviewWidget;
class QPushButton;
class QSpinBox;
class QTextDocument;
class QTimer;
class QToolButton;

class PrintDialog : public QDialog
{
    Q_OBJECT

public:
    explicit PrintDialog(QPrinter *printer, QWidget *parent = nullptr);
    ~PrintDialog() override;

    // True for the dialog's own printer that only feeds the preview. Apps
    // drawing heavy pictures (a PDF's pages) draw them smaller for it.
    bool isPreview(const QPrinter *printer) const;

    // "1-3, 5" as typed under Pages, checked against the document's last
    // page. ok is false for anything that isn't such a list.
    static QPageRanges parseRanges(const QString &text, int last, bool *ok);

    // QTextDocument::print, except that it keeps to the pages in a range
    // like "1, 3" where Qt's prints 1 to 3. The document is laid out for the
    // paper in place, so it should be one made for printing.
    static bool printDocument(QTextDocument *document, QPrinter *printer);

    // The app has connected paintRequested by now, so the first picture is
    // drawn here rather than when the dialog is made.
    int exec() override;

Q_SIGNALS:
    void paintRequested(QPrinter *printer);

private:
    QWidget *field(const QString &label, QWidget *control, QWidget *below = nullptr);
    void fillPrinters();
    void printerChosen();
    void fillPaper(const QPageSize &select);
    void paperChosen(int index);
    QPageSize chosenSize() const;
    void refresh(bool recount);
    void apply(QPrinter *printer, bool preview) const;
    void showPage(int page);
    void syncPosition();
    void updateSummary();
    void moreSettings();
    void print();

    QPrinter *m_printer;
    QPrinter *m_preview;
    QPrintPreviewWidget *m_view = nullptr;
    QComboBox *m_printers = nullptr;
    QSpinBox *m_copies = nullptr;
    QComboBox *m_orientation = nullptr;
    QComboBox *m_pages = nullptr;
    QLineEdit *m_range = nullptr;
    QLabel *m_rangeHint = nullptr;
    QComboBox *m_colour = nullptr;
    QComboBox *m_paper = nullptr;
    QComboBox *m_duplex = nullptr;
    QWidget *m_rangeField = nullptr;
    QWidget *m_duplexField = nullptr;
    QTimer *m_typing = nullptr;
    QToolButton *m_back = nullptr;
    QToolButton *m_forward = nullptr;
    QLabel *m_position = nullptr;
    QLabel *m_summary = nullptr;
    QPushButton *m_print = nullptr;
    QList<QPageSize> m_sizes;
    QPageSize m_chosenSize;
    QPageSize m_defaultSize;
    bool m_allSizes = false;
    QPageRanges m_ranges;
    int m_total = 0;
    int m_page = 1;
    bool m_rangeValid = true;
    bool m_settling = false;
    bool m_started = false;
};
