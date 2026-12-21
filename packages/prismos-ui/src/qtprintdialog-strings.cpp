// Not compiled. Qt's print dialog, as Prism OS patches it for KDE apps
// (build/patches/qt6-base/20-prismos-print-preview.patch), looks its words up
// in this package's catalogue under PrintDialog, the context of
// printdialog.cpp here. These are the few only it shows, there because KDE
// apps can print just a selection or the current page.

#include <QtGlobal>

static const char *const qtPrintDialogStrings[] = {
    QT_TRANSLATE_NOOP("PrintDialog", "Current page"),
    QT_TRANSLATE_NOOP("PrintDialog", "Selection"),
};
