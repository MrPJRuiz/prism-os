#include "printdialog.h"

#include <QComboBox>
#include <QDialogButtonBox>
#include <QDir>
#include <QFileDialog>
#include <QGraphicsColorizeEffect>
#include <QGuiApplication>
#include <QHBoxLayout>
#include <QLabel>
#include <QLineEdit>
#include <QPainter>
#include <QPrintDialog>
#include <QPrintPreviewWidget>
#include <QPrinterInfo>
#include <QPushButton>
#include <QScreen>
#include <QSpinBox>
#include <QStandardPaths>
#include <QStyle>
#include <QAbstractTextDocumentLayout>
#include <QTextDocument>
#include <QTextFrame>
#include <QTimer>
#include <QToolButton>
#include <QVBoxLayout>

PrintDialog::PrintDialog(QPrinter *printer, QWidget *parent)
    : QDialog(parent)
    , m_printer(printer)
    , m_preview(new QPrinter(QPrinter::HighResolution))
{
    setWindowTitle(tr("Print"));
    resize(980, 660);

    auto *options = new QWidget(this);
    options->setFixedWidth(300);
    auto *column = new QVBoxLayout(options);
    column->setContentsMargins(0, 0, 0, 0);
    column->setSpacing(12);

    m_printers = new QComboBox(options);
    m_printers->setObjectName(QStringLiteral("printer"));
    column->addWidget(field(tr("Printer"), m_printers));

    m_copies = new QSpinBox(options);
    m_copies->setObjectName(QStringLiteral("copies"));
    m_copies->setRange(1, 999);
    m_copies->setValue(std::max(1, m_printer->copyCount()));
    column->addWidget(field(tr("Copies"), m_copies));

    m_orientation = new QComboBox(options);
    m_orientation->setObjectName(QStringLiteral("orientation"));
    m_orientation->addItems({tr("Portrait"), tr("Landscape")});
    m_orientation->setCurrentIndex(m_printer->pageLayout().orientation() == QPageLayout::Landscape ? 1 : 0);
    column->addWidget(field(tr("Orientation"), m_orientation));

    m_pages = new QComboBox(options);
    m_pages->setObjectName(QStringLiteral("pages"));
    m_pages->addItems({tr("All pages"), tr("Custom range")});
    column->addWidget(field(tr("Pages"), m_pages));
    m_range = new QLineEdit(options);
    m_range->setObjectName(QStringLiteral("range"));
    m_range->setPlaceholderText(tr("For example 1-3, 5"));
    m_rangeHint = new QLabel(options);
    m_rangeHint->setWordWrap(true);
    m_rangeField = field(QString(), m_range, m_rangeHint);
    column->addWidget(m_rangeField);
    if (!m_printer->pageRanges().isEmpty()) {
        m_pages->setCurrentIndex(1);
        m_range->setText(m_printer->pageRanges().toString());
    }
    m_rangeField->setVisible(m_pages->currentIndex() == 1);

    m_colour = new QComboBox(options);
    m_colour->setObjectName(QStringLiteral("colour"));
    m_colour->addItems({tr("Colour"), tr("Black and white")});
    m_colour->setCurrentIndex(m_printer->colorMode() == QPrinter::GrayScale ? 1 : 0);
    column->addWidget(field(tr("Colour mode"), m_colour));

    m_paper = new QComboBox(options);
    m_paper->setObjectName(QStringLiteral("paper"));
    column->addWidget(field(tr("Paper size"), m_paper));

    m_duplex = new QComboBox(options);
    m_duplex->setObjectName(QStringLiteral("duplex"));
    m_duplex->addItems({tr("Print on one side"), tr("Both sides, flip on long edge"), tr("Both sides, flip on short edge")});
    m_duplexField = field(tr("Print on both sides"), m_duplex);
    column->addWidget(m_duplexField);

    auto *more = new QLabel(QStringLiteral("<a href=\"more\">%1</a>").arg(tr("More settings").toHtmlEscaped()), options);
    more->setTextInteractionFlags(Qt::TextBrowserInteraction);
    connect(more, &QLabel::linkActivated, this, &PrintDialog::moreSettings);
    column->addWidget(more);
    column->addStretch(1);

    auto *buttons = new QDialogButtonBox(options);
    m_print = buttons->addButton(tr("Print"), QDialogButtonBox::AcceptRole);
    m_print->setDefault(true);
    buttons->addButton(QDialogButtonBox::Cancel);
    connect(buttons, &QDialogButtonBox::accepted, this, &PrintDialog::print);
    connect(buttons, &QDialogButtonBox::rejected, this, &QDialog::reject);
    column->addWidget(buttons);

    m_view = new QPrintPreviewWidget(m_preview, this);
    m_view->setViewMode(QPrintPreviewWidget::SinglePageView);
    m_view->setZoomMode(QPrintPreviewWidget::FitInView);
    connect(m_view, &QPrintPreviewWidget::paintRequested, this, &PrintDialog::paintRequested);
    connect(m_view, &QPrintPreviewWidget::previewChanged, this, &PrintDialog::syncPosition);

    m_back = new QToolButton(this);
    m_back->setIcon(QIcon::fromTheme(QStringLiteral("go-previous"), style()->standardIcon(QStyle::SP_ArrowBack)));
    m_back->setToolTip(tr("Previous page"));
    m_back->setAutoRaise(true);
    connect(m_back, &QToolButton::clicked, this, [this] { showPage(m_page - 1); });
    m_forward = new QToolButton(this);
    m_forward->setIcon(QIcon::fromTheme(QStringLiteral("go-next"), style()->standardIcon(QStyle::SP_ArrowForward)));
    m_forward->setToolTip(tr("Next page"));
    m_forward->setAutoRaise(true);
    connect(m_forward, &QToolButton::clicked, this, [this] { showPage(m_page + 1); });
    m_position = new QLabel(this);
    m_summary = new QLabel(this);
    m_summary->setAlignment(Qt::AlignRight | Qt::AlignVCenter);

    auto *steps = new QHBoxLayout;
    steps->addWidget(m_back);
    steps->addWidget(m_position);
    steps->addWidget(m_forward);
    steps->addStretch(1);
    steps->addWidget(m_summary);

    auto *previewSide = new QVBoxLayout;
    previewSide->addWidget(m_view, 1);
    previewSide->addLayout(steps);

    auto *outer = new QHBoxLayout(this);
    outer->setContentsMargins(20, 20, 20, 16);
    outer->setSpacing(20);
    outer->addWidget(options);
    outer->addLayout(previewSide, 1);

    fillPrinters();

    // Typing a range redraws once the typing pauses, not on every key.
    m_typing = new QTimer(this);
    m_typing->setSingleShot(true);
    m_typing->setInterval(350);
    connect(m_typing, &QTimer::timeout, this, [this] { refresh(false); });
    connect(m_range, &QLineEdit::textEdited, m_typing, qOverload<>(&QTimer::start));

    connect(m_printers, &QComboBox::currentIndexChanged, this, &PrintDialog::printerChosen);
    connect(m_copies, &QSpinBox::valueChanged, this, &PrintDialog::updateSummary);
    connect(m_duplex, &QComboBox::currentIndexChanged, this, &PrintDialog::updateSummary);
    connect(m_orientation, &QComboBox::currentIndexChanged, this, [this] { refresh(true); });
    connect(m_paper, &QComboBox::currentIndexChanged, this, [this] { refresh(true); });
    connect(m_colour, &QComboBox::currentIndexChanged, this, [this] { refresh(false); });
    connect(m_pages, &QComboBox::currentIndexChanged, this, [this](int index) {
        m_rangeField->setVisible(index == 1);
        if (index == 1) {
            m_range->setFocus();
        }
        refresh(false);
    });
}

PrintDialog::~PrintDialog()
{
    delete m_view;
    delete m_preview;
}

bool PrintDialog::isPreview(const QPrinter *printer) const
{
    return printer == m_preview;
}

int PrintDialog::exec()
{
    m_started = true;
    refresh(true);
    return QDialog::exec();
}

QWidget *PrintDialog::field(const QString &label, QWidget *control, QWidget *below)
{
    auto *box = new QWidget(control->parentWidget());
    auto *layout = new QVBoxLayout(box);
    layout->setContentsMargins(0, 0, 0, 0);
    layout->setSpacing(4);
    if (!label.isEmpty()) {
        auto *name = new QLabel(label, box);
        name->setBuddy(control);
        layout->addWidget(name);
    }
    layout->addWidget(control);
    if (below) {
        layout->addWidget(below);
    }
    return box;
}

void PrintDialog::fillPrinters()
{
    const QSignalBlocker blocker(m_printers);
    QString chosen;
    if (m_printer->outputFormat() == QPrinter::NativeFormat) {
        chosen = m_printer->printerName().isEmpty() ? QPrinterInfo::defaultPrinterName() : m_printer->printerName();
    }
    const QList<QPrinterInfo> printers = QPrinterInfo::availablePrinters();
    for (const QPrinterInfo &info : printers) {
        m_printers->addItem(info.description().isEmpty() ? info.printerName() : info.description(), info.printerName());
    }
    m_printers->addItem(tr("Save as PDF"), QString());
    const int found = chosen.isEmpty() ? -1 : m_printers->findData(chosen);
    m_printers->setCurrentIndex(found >= 0 ? found : (m_printer->outputFormat() == QPrinter::PdfFormat ? m_printers->count() - 1 : 0));
    printerChosen();
}

void PrintDialog::printerChosen()
{
    m_settling = true;
    const QString name = m_printers->currentData().toString();
    const QPageSize was = m_paper->currentIndex() >= 0 ? m_sizes.value(m_paper->currentIndex()) : m_printer->pageLayout().pageSize();

    QPageSize fallback;
    QList<QPrinter::DuplexMode> duplex;
    if (name.isEmpty()) {
        m_sizes = {QPageSize(QPageSize::A4), QPageSize(QPageSize::Letter), QPageSize(QPageSize::Legal), QPageSize(QPageSize::A3),
                   QPageSize(QPageSize::A5)};
        fallback = m_printer->pageLayout().pageSize();
    } else {
        const QPrinterInfo info = QPrinterInfo::printerInfo(name);
        m_sizes = info.supportedPageSizes();
        fallback = info.defaultPageSize();
        duplex = info.supportedDuplexModes();
    }
    if (m_sizes.isEmpty()) {
        m_sizes = {QPageSize(QPageSize::A4), QPageSize(QPageSize::Letter)};
    }

    {
        const QSignalBlocker blocker(m_paper);
        m_paper->clear();
        int keep = -1;
        int standard = 0;
        for (int i = 0; i < m_sizes.size(); ++i) {
            m_paper->addItem(m_sizes.at(i).name());
            if (keep < 0 && was.isValid() && m_sizes.at(i).isEquivalentTo(was)) {
                keep = i;
            }
            if (fallback.isValid() && m_sizes.at(i).isEquivalentTo(fallback)) {
                standard = i;
            }
        }
        m_paper->setCurrentIndex(keep >= 0 ? keep : standard);
    }

    m_duplexField->setVisible(duplex.contains(QPrinter::DuplexLongSide) || duplex.contains(QPrinter::DuplexShortSide));
    m_settling = false;
    refresh(true);
}

QPageRanges PrintDialog::parseRanges(const QString &text, int last, bool *ok)
{
    *ok = false;
    QPageRanges out;
    const QStringList parts = text.split(u',', Qt::SkipEmptyParts);
    for (const QString &part : parts) {
        const QString piece = part.trimmed();
        if (piece.isEmpty()) {
            continue;
        }
        const qsizetype dash = piece.indexOf(u'-');
        bool fromOk = false;
        bool toOk = true;
        const int from = (dash < 0 ? piece : piece.left(dash)).trimmed().toInt(&fromOk);
        const int to = dash < 0 ? from : piece.mid(dash + 1).trimmed().toInt(&toOk);
        if (!fromOk || !toOk || from < 1 || to < from || (last > 0 && to > last)) {
            return {};
        }
        out.addRange(from, to);
    }
    *ok = !out.isEmpty();
    return out;
}

// Laid out as Qt's QTextDocument::print does: on the printer's own dots,
// 2 cm inside the printable area, the page number at the bottom right.
bool PrintDialog::printDocument(QTextDocument *document, QPrinter *printer)
{
    QPainter painter(printer);
    if (!painter.isActive()) {
        return false;
    }
    const QScreen *screen = QGuiApplication::primaryScreen();
    const qreal sourceDpiX = screen ? screen->logicalDotsPerInchX() : 96.0;
    const qreal sourceDpiY = screen ? screen->logicalDotsPerInchY() : 96.0;
    const qreal scaleX = printer->logicalDpiX() / sourceDpiX;
    const qreal scaleY = printer->logicalDpiY() / sourceDpiY;
    const qreal marginX = 2 / 2.54 * sourceDpiX;
    const qreal marginY = 2 / 2.54 * sourceDpiY;

    QAbstractTextDocumentLayout *layout = document->documentLayout();
    layout->setPaintDevice(printer);
    QTextFrameFormat frame = document->rootFrame()->frameFormat();
    frame.setLeftMargin(marginX);
    frame.setRightMargin(marginX);
    frame.setTopMargin(marginY);
    frame.setBottomMargin(marginY);
    document->rootFrame()->setFrameFormat(frame);
    const QRectF body(0, 0, printer->width(), printer->height());
    document->setPageSize(body.size());
    const QPointF numberAt(body.width() - marginX * scaleX,
                           body.height() - marginY * scaleY + QFontMetrics(document->defaultFont(), printer).ascent() + 5 * printer->logicalDpiY() / 72.0);

    const QPageRanges ranges = printer->pageRanges();
    const int count = document->pageCount();
    bool first = true;
    for (int page = 1; page <= count; ++page) {
        if (!ranges.isEmpty() && !ranges.contains(page)) {
            continue;
        }
        if (!first && !printer->newPage()) {
            break;
        }
        first = false;
        const QRectF view(0, (page - 1) * body.height(), body.width(), body.height());
        painter.save();
        painter.translate(0, -view.top());
        painter.setClipRect(view);
        QAbstractTextDocumentLayout::PaintContext context;
        context.clip = view;
        // Black ink whatever the desktop's text colour is.
        context.palette.setColor(QPalette::Text, Qt::black);
        layout->draw(&painter, context);
        painter.setClipping(false);
        painter.setFont(document->defaultFont());
        const QString number = QString::number(page);
        painter.drawText(qRound(numberAt.x() - painter.fontMetrics().horizontalAdvance(number)), qRound(numberAt.y() + view.top()), number);
        painter.restore();
    }
    // The preview's printer goes with the dialog.
    layout->setPaintDevice(nullptr);
    return painter.end();
}

void PrintDialog::apply(QPrinter *printer, bool preview) const
{
    const QString name = m_printers->currentData().toString();
    if (name.isEmpty()) {
        if (printer->outputFormat() != QPrinter::PdfFormat) {
            printer->setOutputFormat(QPrinter::PdfFormat);
        }
    } else {
        if (printer->outputFormat() != QPrinter::NativeFormat) {
            printer->setOutputFormat(QPrinter::NativeFormat);
        }
        if (printer->printerName() != name) {
            printer->setPrinterName(name);
        }
    }
    if (m_paper->currentIndex() >= 0) {
        printer->setPageSize(m_sizes.value(m_paper->currentIndex()));
    }
    printer->setPageOrientation(m_orientation->currentIndex() == 1 ? QPageLayout::Landscape : QPageLayout::Portrait);
    printer->setColorMode(m_colour->currentIndex() == 1 ? QPrinter::GrayScale : QPrinter::Color);
    if (!preview) {
        static const QPrinter::DuplexMode modes[] = {QPrinter::DuplexNone, QPrinter::DuplexLongSide, QPrinter::DuplexShortSide};
        printer->setDuplex(m_duplexField->isVisibleTo(this) ? modes[m_duplex->currentIndex()] : QPrinter::DuplexNone);
        printer->setCopyCount(m_copies->value());
    } else {
        printer->setDocName(m_printer->docName());
        printer->setFullPage(m_printer->fullPage());
    }
    const bool custom = m_pages->currentIndex() == 1 && m_rangeValid && !m_ranges.isEmpty();
    printer->setPageRanges(custom ? m_ranges : QPageRanges());
    printer->setPrintRange(custom ? QPrinter::PageRange : QPrinter::AllPages);
}

void PrintDialog::refresh(bool recount)
{
    if (m_settling || !m_started) {
        return;
    }
    m_typing->stop();
    const bool custom = m_pages->currentIndex() == 1;

    // A custom range is checked against the whole document, so a change of
    // paper or orientation, which can change how many pages there are,
    // first lays out every page.
    if (recount || m_total == 0) {
        m_rangeValid = true;
        m_ranges = QPageRanges();
        apply(m_preview, true);
        m_view->updatePreview();
        m_total = m_view->pageCount();
        if (!custom) {
            m_page = 1;
        }
    }

    if (custom) {
        bool ok = false;
        m_ranges = parseRanges(m_range->text(), m_total, &ok);
        m_rangeValid = ok;
        if (!ok && !m_range->text().trimmed().isEmpty()) {
            m_rangeHint->setText(m_total == 1 ? tr("This document has 1 page.")
                                              : tr("Type page numbers from 1 to %1, like 1-3, 5").arg(m_total));
        } else {
            m_rangeHint->clear();
        }
    } else {
        m_rangeValid = true;
        m_ranges = QPageRanges();
        m_rangeHint->clear();
    }
    m_rangeHint->setVisible(!m_rangeHint->text().isEmpty());

    // Recounting already drew every page; a range draws again with just
    // its pages. A bad range keeps the last good picture.
    const bool drawn = (recount || m_total == 0) && m_ranges.isEmpty();
    if (!drawn && m_rangeValid) {
        apply(m_preview, true);
        m_view->updatePreview();
    }

    // Black and white shows as grey, as it will come out. Colorize with
    // black and full strength leaves only the grey.
    if (m_colour->currentIndex() == 1) {
        if (!m_view->graphicsEffect()) {
            auto *grey = new QGraphicsColorizeEffect(m_view);
            grey->setColor(Qt::black);
            grey->setStrength(1.0);
            m_view->setGraphicsEffect(grey);
        }
    } else if (m_view->graphicsEffect()) {
        m_view->setGraphicsEffect(nullptr);
    }

    m_print->setEnabled(!custom || (m_rangeValid && !m_ranges.isEmpty()));
    showPage(std::clamp(m_page, 1, std::max(1, m_view->pageCount())));
    updateSummary();
}

void PrintDialog::showPage(int page)
{
    const int count = std::max(1, m_view->pageCount());
    m_page = std::clamp(page, 1, count);
    m_view->setCurrentPage(m_page);
    syncPosition();
}

void PrintDialog::syncPosition()
{
    const int count = std::max(1, m_view->pageCount());
    m_page = std::clamp(m_view->currentPage(), 1, count);
    m_position->setText(tr("%1 of %2").arg(m_page).arg(count));
    m_back->setEnabled(m_page > 1);
    m_forward->setEnabled(m_page < count);
}

void PrintDialog::updateSummary()
{
    const int pages = std::max(1, m_view->pageCount());
    const bool bothSides = m_duplexField->isVisibleTo(this) && m_duplex->currentIndex() > 0;
    const int sheets = (bothSides ? (pages + 1) / 2 : pages) * m_copies->value();
    if (m_printers->currentData().toString().isEmpty()) {
        m_summary->setText(pages == 1 ? tr("1 page") : tr("%n pages", "", pages));
    } else {
        m_summary->setText(sheets == 1 ? tr("1 sheet of paper") : tr("%n sheets of paper", "", sheets));
    }
}

// Qt's own dialog, for what this one leaves out: pages per sheet, page
// order, margins and the printer's own features. Its Print button prints.
void PrintDialog::moreSettings()
{
    if (m_pages->currentIndex() == 1 && !m_rangeValid) {
        return;
    }
    apply(m_printer, false);
    QPrintDialog dialog(m_printer, this);
    dialog.setWindowTitle(windowTitle());
    dialog.setMinMax(1, std::max(1, m_total));
    dialog.setOption(QAbstractPrintDialog::PrintPageRange, true);
    if (dialog.exec() == QDialog::Accepted) {
        accept();
    }
}

void PrintDialog::print()
{
    if (m_pages->currentIndex() == 1 && (!m_rangeValid || m_ranges.isEmpty())) {
        return;
    }
    if (m_printers->currentData().toString().isEmpty()) {
        QString name = m_printer->docName().trimmed();
        name.replace(u'/', u' ');
        if (name.isEmpty()) {
            name = tr("Document");
        }
        const QString folder = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation);
        const QString file = QFileDialog::getSaveFileName(this, tr("Save as PDF"), QDir(folder).filePath(name + QStringLiteral(".pdf")),
                                                          tr("PDF document (*.pdf)"));
        if (file.isEmpty()) {
            return;
        }
        apply(m_printer, false);
        m_printer->setOutputFileName(file.endsWith(QLatin1String(".pdf"), Qt::CaseInsensitive) ? file : file + QStringLiteral(".pdf"));
    } else {
        apply(m_printer, false);
    }
    accept();
}
