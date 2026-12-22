// What a Windows app is typed when an input method writes the text, with no
// Windows: a client that is never connected keeps what it was asked to send.

#include "client.h"
#include "input.h"
#include "keymap.h"
#include "rail.h"
#include "railwindow.h"

#include <QFile>
#include <QInputMethodEvent>
#include <QTemporaryDir>
#include <QTest>

#include <qpa/qwindowsysteminterface.h>

#include <freerdp/window.h>

namespace
{
class Typed : public Client
{
public:
    void sendKey(bool down, bool, quint32 scancode) override
    {
        log += (down ? QStringLiteral("+%1 ") : QStringLiteral("-%1 ")).arg(scancode, 0, 16);
        // An app's text box: Backspace takes one character away.
        if (down && scancode == 0x0E && !text.isEmpty()) {
            text.chop(text.size() > 1 && text.back().isLowSurrogate() ? 2 : 1);
            ++backspaces;
        }
    }
    void sendUnicode(bool down, quint16 code) override
    {
        if (down) {
            text += QChar(code);
        }
    }
    QString text;
    QString log;
    int backspaces = 0;
};

void preedit(rdpinput::Composition &c, Client *client, const QString &text)
{
    const QInputMethodEvent e(text, {});
    c.take(client, &e);
}

void commit(rdpinput::Composition &c, Client *client, const QString &text, int from = 0, int length = 0)
{
    QInputMethodEvent e;
    e.setCommitString(text, from, length);
    c.take(client, &e);
}
}

class InputTest : public QObject
{
    Q_OBJECT

    QTemporaryDir m_config;

    void write(const QString &name, const QByteArray &content)
    {
        QFile f(m_config.filePath(name));
        QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
        f.write(content);
    }

    static bool enabled(QObject *window)
    {
        QInputMethodQueryEvent query(Qt::ImEnabled);
        QCoreApplication::sendEvent(window, &query);
        return query.value(Qt::ImEnabled).toBool();
    }

private Q_SLOTS:
    void init()
    {
        qputenv("XDG_CONFIG_HOME", m_config.path().toUtf8());
        qunsetenv("QT_IM_MODULE");
        qunsetenv("QT_IM_MODULES");
        write(QStringLiteral("kwinrc"), "");
    }

    void committedText()
    {
        Typed client;
        rdpinput::Composition c;
        commit(c, &client, QStringLiteral("ế你😀"));
        QCOMPARE(client.text, QStringLiteral("ế你😀"));
        QVERIFY(client.log.isEmpty());
        QVERIFY(!c.active());
        commit(c, &client, QStringLiteral("a\n\t"));
        QCOMPARE(client.log, QStringLiteral("+1c -1c +f -f "));
    }

    // Bamboo, Unikey, pinyin: the word changes as it is composed.
    void wordBeingComposed()
    {
        Typed client;
        rdpinput::Composition c;
        for (const char *step : {"t", "ti", "tie", "tiê", "tiên", "tiêng", "tiếng"}) {
            preedit(c, &client, QString::fromUtf8(step));
            QCOMPARE(client.text, QString::fromUtf8(step));
        }
        // e to ê, then êng to ếng: nothing else is typed again.
        QCOMPARE(client.backspaces, 4);
        commit(c, &client, QStringLiteral("tiếng "));
        QCOMPARE(client.backspaces, 4);
        QCOMPARE(client.text, QStringLiteral("tiếng "));
        preedit(c, &client, QStringLiteral("ni hao"));
        commit(c, &client, QStringLiteral("你好"));
        QCOMPARE(client.text, QStringLiteral("tiếng 你好"));
        // Given up with Escape.
        preedit(c, &client, QStringLiteral("abc"));
        preedit(c, &client, QString());
        QCOMPARE(client.text, QStringLiteral("tiếng 你好"));
        QVERIFY(!c.active());
    }

    // Japanese commits the first part of a sentence and goes on with the rest.
    void commitWithMoreToCome()
    {
        Typed client;
        rdpinput::Composition c;
        preedit(c, &client, QStringLiteral("きょうは"));
        QInputMethodEvent e(QStringLiteral("は"), {});
        e.setCommitString(QStringLiteral("今日"));
        c.take(&client, &e);
        QCOMPARE(client.text, QStringLiteral("今日は"));
        commit(c, &client, QStringLiteral("は"));
        QCOMPARE(client.text, QStringLiteral("今日は"));
    }

    void surrogatesStayWhole()
    {
        Typed client;
        rdpinput::Composition c;
        // The same first half, another second half.
        preedit(c, &client, QStringLiteral("😀"));
        preedit(c, &client, QStringLiteral("😁"));
        QCOMPARE(client.text, QStringLiteral("😁"));
        QCOMPARE(client.backspaces, 1);
    }

    void textTakenBack()
    {
        Typed client;
        rdpinput::Composition c;
        commit(c, &client, QStringLiteral("viet"));
        commit(c, &client, QStringLiteral("iệt"), -3, 3);
        QCOMPARE(client.text, QStringLiteral("việt"));
    }

    void leftBehind()
    {
        Typed client;
        rdpinput::Composition c;
        preedit(c, &client, QStringLiteral("abc"));
        c.forget();
        commit(c, &client, QStringLiteral("d"));
        QCOMPARE(client.text, QStringLiteral("abcd"));
    }

    void keys()
    {
        Typed client;
        QList<quint32> down;
        // A key on the keyboard stays its scancode, whatever it types.
        QKeyEvent press(QEvent::KeyPress, Qt::Key_AltGr, Qt::NoModifier, 100 + 8, 0, 0);
        rdpinput::key(&client, &press, true, down);
        QKeyEvent dead(QEvent::KeyPress, Qt::Key_Dead_Acute, Qt::NoModifier, 40 + 8, 0, 0, QStringLiteral("´"));
        rdpinput::key(&client, &dead, true, down);
        QCOMPARE(client.log, QStringLiteral("+138 +28 "));
        QVERIFY(client.text.isEmpty());
        rdpinput::releaseAll(&client, down);
        client.log.clear();
        // One an input method sends by name.
        QKeyEvent named(QEvent::KeyPress, Qt::Key_Backspace, Qt::NoModifier, QStringLiteral("\b"));
        rdpinput::key(&client, &named, true, down);
        QKeyEvent up(QEvent::KeyRelease, Qt::Key_Backspace, Qt::NoModifier);
        rdpinput::key(&client, &up, false, down);
        QCOMPARE(client.log, QStringLiteral("+e -e "));
        QVERIFY(down.isEmpty());
    }

    void appWindow()
    {
        Typed client;
        Rail rail(&client, 1.0);
        Q_EMIT client.desktopSynced();
        RailOrder o;
        o.id = 0x100;
        o.created = true;
        o.fields = WINDOW_ORDER_FIELD_STYLE | WINDOW_ORDER_FIELD_SHOW | WINDOW_ORDER_FIELD_TITLE | WINDOW_ORDER_FIELD_WND_OFFSET
                   | WINDOW_ORDER_FIELD_WND_SIZE | WINDOW_ORDER_FIELD_OWNER;
        o.style = WS_CAPTION | WS_SYSMENU | WS_THICKFRAME;
        o.showState = 5;
        o.title = QStringLiteral("Word");
        o.offset = QPoint(100, 100);
        o.size = QSize(800, 600);
        Q_EMIT client.windowChanged(o);
        RailWindow *w = rail.window(0x100);
        QVERIFY(w);

        // Without a typing method, or with only the on-screen keyboard, keys
        // are left alone: dead keys are Windows' to put together.
        QVERIFY(!enabled(w));
        write(QStringLiteral("kwinrc"), "[Wayland]\nInputMethod[$e]=/usr/share/applications/org.kde.plasma.keyboard.desktop\n");
        QVERIFY(!enabled(w));
        write(QStringLiteral("kwinrc"), "[Wayland]\nInputMethod[$e]=/usr/share/applications/org.fcitx.Fcitx5.desktop\n");
        QVERIFY(enabled(w));
        write(QStringLiteral("kwinrc"), "");
        qputenv("QT_IM_MODULE", "ibus");
        QVERIFY(enabled(w));

        // Lotus: the letter as typed, a mark, Backspace for both as keys,
        // then the letter with its accent. The keys wait in Qt's queue and
        // still have to reach Windows before the text.
        QInputMethodEvent typed;
        typed.setCommitString(QStringLiteral("e·"));
        QCoreApplication::sendEvent(w, &typed);
        for (int i = 0; i < 2; ++i) {
            for (const QEvent::Type t : {QEvent::KeyPress, QEvent::KeyRelease}) {
                QWindowSystemInterface::handleExtendedKeyEvent(
                    w, t, Qt::Key_Backspace, Qt::NoModifier, 14 + 8, 0, 0, QStringLiteral("\b"));
            }
        }
        QInputMethodEvent accent;
        accent.setCommitString(QStringLiteral("ê"));
        QCoreApplication::sendEvent(w, &accent);
        QCOMPARE(client.text, QStringLiteral("ê"));
        QCOMPARE(client.backspaces, 2);
    }

    void layoutSentToWindows()
    {
        write(QStringLiteral("kxkbrc"), "[Layout]\nLayoutList=de\nVariantList=\n");
        QCOMPARE(keymap::windowsLayout(), 0x00000407u);
        write(QStringLiteral("kxkbrc"), "[Layout]\nLayoutList=us,us\nVariantList=intl,\n");
        QCOMPARE(keymap::windowsLayout(), 0x00020409u);
        write(QStringLiteral("kxkbrc"), "[Layout]\nLayoutList=vn,us\nVariantList=,\n");
        QCOMPARE(keymap::windowsLayout(), 0x0000042Au);
    }
};

QTEST_MAIN(InputTest)
#include "input-test.moc"
