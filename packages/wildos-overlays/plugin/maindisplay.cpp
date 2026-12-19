#include "maindisplay.h"

#include "qwayland-kde-output-order-v1.h"

#include <QGuiApplication>
#include <QScreen>
#include <QWaylandClientExtensionTemplate>

class OutputOrder : public QWaylandClientExtensionTemplate<OutputOrder>, public QtWayland::kde_output_order_v1
{
public:
    explicit OutputOrder(MainDisplay *owner)
        : QWaylandClientExtensionTemplate<OutputOrder>(1)
        , m_owner(owner)
    {
        initialize();
    }

    ~OutputOrder() override
    {
        if (isActive()) {
            destroy();
        }
    }

protected:
    void kde_output_order_v1_output(const QString &name) override
    {
        if (m_done) {
            m_pending.clear();
            m_done = false;
        }
        m_pending << name;
    }

    void kde_output_order_v1_done() override
    {
        m_done = true;
        m_owner->setOrder(m_pending);
    }

private:
    MainDisplay *m_owner;
    QStringList m_pending;
    bool m_done = false;
};

// Kept for the life of the process and never deleted: at exit the Wayland
// connection can go before an object parented to the application would.
MainDisplay *MainDisplay::instance()
{
    static MainDisplay *display = new MainDisplay;
    return display;
}

MainDisplay::MainDisplay()
{
    if (QGuiApplication::platformName().startsWith(QLatin1String("wayland"))) {
        m_watcher = std::make_unique<OutputOrder>(this);
    }
}

MainDisplay::~MainDisplay() = default;

void MainDisplay::setOrder(const QStringList &order)
{
    m_order = order;
}

// The first name in KWin's order that is a screen Qt knows: a display just
// unplugged can still lead the list for a moment.
QScreen *MainDisplay::screen() const
{
    const auto screens = QGuiApplication::screens();
    for (const QString &name : m_order) {
        for (QScreen *screen : screens) {
            if (screen->name() == name) {
                return screen;
            }
        }
    }
    return QGuiApplication::primaryScreen();
}
