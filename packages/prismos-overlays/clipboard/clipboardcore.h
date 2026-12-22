#pragma once

#include <QObject>

class LinkedClipboard;
class PanelApp;
class QQmlContext;
class QQmlEngine;
class SecretWiper;

// Everything the clipboard panel is, apart from the program around it:
// its history, the secret wiper and the QML, created in whatever engine it
// is given. prismos-clipboard runs it on its own; prismos-session loads it as
// a part beside the other helpers.
#if defined(PRISMOS_BUILD_CLIPBOARD)
#define PRISMOS_CLIPBOARD_API Q_DECL_EXPORT
#else
#define PRISMOS_CLIPBOARD_API Q_DECL_IMPORT
#endif
class PRISMOS_CLIPBOARD_API ClipboardCore : public QObject
{
    Q_OBJECT

public:
    explicit ClipboardCore(QObject *parent = nullptr);
    ~ClipboardCore() override;

    bool load(QQmlEngine *engine);
    PanelApp *panel() const;
    LinkedClipboard *linked() const { return m_linked; }

private:
    PanelApp *m_panel;
    SecretWiper *m_wiper;
    LinkedClipboard *m_linked;
    QQmlContext *m_context = nullptr;
    QObject *m_root = nullptr;
};
