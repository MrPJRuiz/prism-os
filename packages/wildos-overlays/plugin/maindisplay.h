#pragma once

#include <QObject>
#include <QStringList>

#include <memory>

class QScreen;
class OutputOrder;

// The display the person made their main one in Settings > Display.
//
// Qt's own primary screen on Wayland is only the first output KWin
// announced, which is the order the graphics card lists its connectors in
// (HDMI before DisplayPort, say) and never changes with the setting. KWin
// says the chosen order through kde_output_order_v1, the protocol Plasma's
// taskbar follows, so pop-ups placed by this go where the taskbar is.
class MainDisplay : public QObject
{
    Q_OBJECT

public:
    static MainDisplay *instance();
    ~MainDisplay() override;

    // The main display, or Qt's primary screen when KWin has not said yet
    // or under X11, where Qt's primary is the one chosen.
    QScreen *screen() const;

private:
    MainDisplay();
    friend class OutputOrder;
    void setOrder(const QStringList &order);

    std::unique_ptr<OutputOrder> m_watcher;
    // Connector names as KWin sends them, the main display first.
    QStringList m_order;
};
