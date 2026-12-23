// Run in an isolated desktop with an empty home, never on user files.
#include <QApplication>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
#include <QTest>
#include <QQuickStyle>

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    QQuickStyle::setStyle("Basic");
    QQmlApplicationEngine engine;
    engine.loadData(R"(
        import QtQuick
        import PrismOS.Desktop
        Window {
            width: 1280; height: 800; visible: true
            DesktopView { anchors.fill: parent; area: Qt.rect(0,0,1280,750); primary: false }
        }
    )");
    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().value(0));
    if (!window) return 1;
    QTest::qWait(250);
    for (QPoint click : {QPoint(550,240), QPoint(1270,739), QPoint(1,1), QPoint(370,120)}) {
        QTest::mouseClick(window, Qt::RightButton, {}, click);
        QTest::qWait(350);
        QObject *menu = nullptr;
        for (auto *obj : window->findChildren<QObject *>()) {
            if (obj->inherits("QQuickMenu") && obj->property("visible").toBool()) menu = obj;
        }
        if (!menu) qFatal("No context menu");
        const int x = menu->property("x").toInt(), y = menu->property("y").toInt();
        const int w = menu->property("width").toInt(), h = menu->property("height").toInt();
        qInfo() << "Click" << click << "menu" << QRect(x,y,w,h);
        if (w < 180 || h < 200 || x < 0 || y < 0 || x+w > 1280 || y+h > 750 ||
            qAbs(x - qBound(6,click.x(),1274-w)) > 2 ||
            qAbs(y - qBound(6,click.y(),744-h)) > 2) return 2;
        QTest::keyClick(window, Qt::Key_Escape);
        QTest::qWait(250);
        if (menu->property("visible").toBool()) return 3;
    }
    qInfo("PASS desktop menu placement");
}
