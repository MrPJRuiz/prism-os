/* Looks inside a running Calamares, for check-pages.py.
 *
 * A Qt "generic plugin", which Qt loads into any program when
 * QT_QPA_GENERIC_PLUGINS names it, so the real installer is tested unchanged.
 * It listens on the socket in PRISMOS_PROBE and answers one JSON request per
 * line:
 *   {"do": "eval", "page": "licence", "js": "..."}  in that page's own scope
 *   {"do": "show", "page": "finishedq"}  brings a page up without the steps before
 *   {"do": "choose", "last": true}  picks the first or last visible radio button
 *   {"do": "texts"}     every text on screen, and what is wrong with its fit
 *   {"do": "shot", "file": "..."}
 *   {"do": "pseudo", "on": true}  every translated text gets marks round it
 *                       and grows by half or more, as if in a long language
 */
#include <QApplication>
#include <QAbstractButton>
#include <QEvent>
#include <QGenericPlugin>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLabel>
#include <QLocalServer>
#include <QLocalSocket>
#include <QPainter>
#include <QRadioButton>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQmlExpression>
#include <QQuickItem>
#include <QQuickWidget>
#include <QQuickWindow>
#include <QStackedWidget>
#include <QTranslator>

class Pseudo : public QTranslator
{
public:
    bool isEmpty() const override { return false; }
    QString translate(const char *, const char *source, const char *, int n) const override
    {
        QString text = QString::fromUtf8(source);
        // Calamares asks for these to find out things, not to show them.
        if (text.isEmpty() || text == QLatin1String("QT_LAYOUT_DIRECTION"))
            return QString();
        if (n >= 0)
            text.replace(QLatin1String("%n"), QString::number(n));
        const qsizetype length = text.size();
        qsizetype extra = length < 10 ? length : length < 30 ? length * 7 / 10 : length / 2;
        QString pad;
        while (extra > 0) {
            pad += QStringLiteral(" ") + QString(qMin<qsizetype>(extra, 7), u'\u00eb');
            extra -= 8;
        }
        return u'\u27e6' + text + pad + u'\u27e7';
    }
};

class Probe : public QObject
{
    Q_OBJECT
public:
    Probe()
    {
        const QString path = qEnvironmentVariable("PRISMOS_PROBE");
        QLocalServer::removeServer(path);
        m_server.listen(path);
        connect(&m_server, &QLocalServer::newConnection, this, [this] {
            QLocalSocket *socket = m_server.nextPendingConnection();
            connect(socket, &QLocalSocket::readyRead, this, [this, socket] {
                while (socket->canReadLine()) {
                    const QJsonObject answer = handle(QJsonDocument::fromJson(socket->readLine()).object());
                    socket->write(QJsonDocument(answer).toJson(QJsonDocument::Compact) + '\n');
                }
            });
        });
    }

private:
    QJsonObject handle(const QJsonObject &request)
    {
        const QString what = request["do"].toString();
        if (what == "eval")
            return eval(request["page"].toString(), request["js"].toString());
        if (what == "show")
            return {{"ok", show(request["page"].toString())}};
        if (what == "choose") {
            QList<QRadioButton *> found;
            for (QWidget *widget : QApplication::allWidgets()) {
                if (auto *radio = qobject_cast<QRadioButton *>(widget); radio && radio->isVisible())
                    found.append(radio);
            }
            std::sort(found.begin(), found.end(), [](QWidget *a, QWidget *b) {
                return a->mapToGlobal(QPoint()).y() < b->mapToGlobal(QPoint()).y();
            });
            if (found.isEmpty())
                return {{"error", "nothing to choose"}};
            (request["last"].toBool() ? found.last() : found.first())->click();
            return {{"ok", found.size()}};
        }
        if (what == "texts")
            return {{"texts", texts()}};
        if (what == "shot")
            return {{"ok", shot(request["file"].toString())}};
        if (what == "pseudo") {
            if (request["on"].toBool())
                qApp->installTranslator(&m_pseudo);
            else
                qApp->removeTranslator(&m_pseudo);
            for (QQuickWidget *view : views())
                view->engine()->retranslate();
            return {{"ok", true}};
        }
        return {{"error", "unknown request"}};
    }

    static QList<QQuickWidget *> views()
    {
        QList<QQuickWidget *> out;
        for (QWidget *widget : QApplication::allWidgets()) {
            if (auto *view = qobject_cast<QQuickWidget *>(widget); view && view->rootObject())
                out.append(view);
        }
        return out;
    }

    static QJsonObject eval(const QString &page, const QString &js)
    {
        for (QQuickWidget *view : views()) {
            QObject *root = view->rootObject();
            QQmlContext *context = qmlContext(root);
            if (!context || !context->baseUrl().path().endsWith(u'/' + page + QStringLiteral(".qml")))
                continue;
            QQmlExpression expression(context, root, js);
            const QVariant value = expression.evaluate();
            if (expression.hasError())
                return {{"error", expression.error().toString()}};
            return {{"value", QJsonValue::fromVariant(value.userType() == qMetaTypeId<QJSValue>()
                                                          ? value.value<QJSValue>().toVariant()
                                                          : value)}};
        }
        return {{"error", "no page " + page}};
    }

    static bool show(const QString &page)
    {
        for (QQuickWidget *view : views()) {
            if (view->source().fileName() != page + QStringLiteral(".qml"))
                continue;
            QWidget *child = view;
            for (QWidget *parent = view->parentWidget(); parent; child = parent, parent = parent->parentWidget()) {
                if (auto *stack = qobject_cast<QStackedWidget *>(parent))
                    stack->setCurrentWidget(child);
            }
            return true;
        }
        return false;
    }

    struct Seen { QString text; QRectF box; QRectF shown; QString where; QStringList wrong; };

    static void walk(QQuickItem *item, const QRectF &clip, const QRectF &window, const QString &where, QList<Seen> &out)
    {
        if (!item->isVisible() || item->opacity() < 0.05)
            return;
        QRectF visible = clip;
        const QRectF box = item->mapRectToScene(QRectF(0, 0, item->width(), item->height()));
        // What can be scrolled to, and what shows right now.
        const QRectF shown = item->clip() || item->inherits("QQuickFlickable") ? window & box : window;
        if (item->inherits("QQuickFlickable"))
            visible = QRectF(box.x(), -1e6, box.width(), 2e6);
        else if (item->clip())
            visible = clip & box;
        if (item->inherits("QQuickText")) {
            Seen seen;
            seen.text = item->property("text").toString();
            const qreal contentW = item->property("contentWidth").toReal();
            const qreal contentH = item->property("contentHeight").toReal();
            seen.box = box;
            seen.shown = box & window;
            seen.where = where;
            if (!seen.text.isEmpty()) {
                if (item->property("truncated").toBool())
                    seen.wrong << "cut short";
                if (contentW > item->width() + 1.5)
                    seen.wrong << QString("%1 too wide").arg(qCeil(contentW - item->width()));
                if (contentH > item->height() + 1.5)
                    seen.wrong << QString("%1 too tall").arg(qCeil(contentH - item->height()));
                if (box.left() < visible.left() - 1.5 || box.right() > visible.right() + 1.5
                    || box.top() < visible.top() - 1.5 || box.bottom() > visible.bottom() + 1.5)
                    seen.wrong << "outside its page";
                out.append(seen);
            }
        }
        for (QQuickItem *child : item->childItems())
            walk(child, visible, shown, where, out);
    }

    static QJsonArray texts()
    {
        QJsonArray out;
        const auto add = [&out](const QList<Seen> &seen) {
            for (qsizetype i = 0; i < seen.size(); ++i) {
                QStringList wrong = seen[i].wrong;
                for (qsizetype j = 0; j < i; ++j) {
                    const QRectF both = seen[i].shown & seen[j].shown;
                    if (both.width() > 2 && both.height() > 2)
                        wrong << "over \"" + seen[j].text.left(30) + '"';
                }
                out.append(QJsonObject{{"text", seen[i].text}, {"where", seen[i].where},
                                       {"wrong", QJsonArray::fromStringList(wrong)}});
            }
        };
        for (QQuickWidget *view : views()) {
            if (!view->isVisible())
                continue;
            QList<Seen> seen;
            walk(view->rootObject(), QRectF(QPointF(), view->size()), QRectF(QPointF(), view->size()), view->source().fileName(), seen);
            add(seen);
        }
        for (QWindow *window : QGuiApplication::allWindows()) {
            auto *quick = qobject_cast<QQuickWindow *>(window);
            if (!quick || !quick->isVisible() || !quick->handle())
                continue;
            QList<Seen> seen;
            walk(quick->contentItem(), QRectF(QPointF(), quick->size()), QRectF(QPointF(), quick->size()), "window", seen);
            add(seen);
        }
        for (QWidget *widget : QApplication::allWidgets()) {
            if (!widget->isVisible())
                continue;
            QString text;
            QStringList wrong;
            if (auto *label = qobject_cast<QLabel *>(widget)) {
                text = label->text();
                const int needed = label->wordWrap() ? label->heightForWidth(label->width()) : label->sizeHint().height();
                if (!label->wordWrap() && label->sizeHint().width() > label->width() + 1)
                    wrong << QString("%1 too wide").arg(label->sizeHint().width() - label->width());
                if (needed > label->height() + 1)
                    wrong << QString("%1 too tall").arg(needed - label->height());
            } else if (auto *button = qobject_cast<QAbstractButton *>(widget)) {
                text = button->text();
                if (button->sizeHint().width() > button->width() + 1)
                    wrong << QString("%1 too wide").arg(button->sizeHint().width() - button->width());
            }
            if (text.isEmpty())
                continue;
            if (widget->window()->width() < widget->mapTo(widget->window(), QPoint(widget->width(), 0)).x())
                wrong << "outside the window";
            out.append(QJsonObject{{"text", text}, {"where", QString(widget->metaObject()->className()) + '#' + widget->objectName()},
                                   {"wrong", QJsonArray::fromStringList(wrong)}});
        }
        return out;
    }

    static bool shot(const QString &file)
    {
        QImage image;
        for (QWidget *widget : QApplication::topLevelWidgets()) {
            if (widget->isVisible() && widget->width() > 300)
                image = widget->grab().toImage().convertToFormat(QImage::Format_RGB32);
        }
        for (QWindow *window : QGuiApplication::allWindows()) {
            auto *quick = qobject_cast<QQuickWindow *>(window);
            if (quick && quick->isVisible() && quick->handle() && quick->width() > 300 && !image.isNull()) {
                const QImage over = quick->grabWindow();
                QPainter painter(&image);
                painter.fillRect(image.rect(), QColor(0, 0, 0, 120));
                painter.drawImage((image.width() - over.width()) / 2, (image.height() - over.height()) / 2, over);
            }
        }
        return image.save(file);
    }

    QLocalServer m_server;
    Pseudo m_pseudo;
};

class ProbePlugin : public QGenericPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QGenericPluginFactoryInterface_iid FILE "probe.json")
public:
    QObject *create(const QString &, const QString &) override { return new Probe; }
};

#include "probe.moc"
