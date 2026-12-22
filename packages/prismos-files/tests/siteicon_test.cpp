#include "fileops.h"
#include "foldermodel.h"
#include "weblinks.h"

#include <QApplication>
#include <QDir>
#include <QHash>
#include <QPainter>
#include <QTcpServer>
#include <QTcpSocket>
#include <QTemporaryDir>
#include <QTest>

// Shortcuts to web pages, against a site on this PC: which of its icons is
// picked, and that a shortcut nobody just made never reaches the site.
class SiteIconTest : public QObject
{
    Q_OBJECT

private:
    QTcpServer m_server;
    QHash<QByteArray, QByteArray> m_files;
    QList<QByteArray> m_asked;

    static QByteArray png(int size, const QColor &colour, const char *format = "PNG")
    {
        QImage image(size, size, QImage::Format_ARGB32);
        image.fill(colour);
        QByteArray data;
        QBuffer buffer(&data);
        buffer.open(QIODevice::WriteOnly);
        image.save(&buffer, format);
        return data;
    }

    QUrl site(const QString &path) const { return QUrl(QStringLiteral("http://127.0.0.1:%1%2").arg(m_server.serverPort()).arg(path)); }

    // The picture the shortcut ends up with, or a null one.
    QImage fetched()
    {
        const WebLinks::Link link{site(QStringLiteral("/page/once?token=1")), QStringLiteral("A page")};
        const QString file = QDir::homePath() + QStringLiteral("/A page.desktop");
        QFile out(file);
        if (!out.open(QIODevice::WriteOnly)) {
            return {};
        }
        out.write(WebLinks::desktopEntry(link));
        out.close();
        bool finished = false;
        QImage icon;
        new SiteIcon::Finder(link.url, [&](const QImage &found) {
            icon = found;
            finished = true;
        });
        if (!QTest::qWaitFor([&] { return finished; }, 30000)) {
            qWarning("no answer");
        }
        return icon;
    }

private Q_SLOTS:
    void initTestCase()
    {
        connect(&m_server, &QTcpServer::newConnection, this, [this] {
            QTcpSocket *socket = m_server.nextPendingConnection();
            connect(socket, &QTcpSocket::readyRead, this, [this, socket] {
                const QByteArray path = socket->readAll().split(' ').value(1);
                m_asked.append(path);
                const bool known = m_files.contains(path);
                const QByteArray body = known ? m_files.value(path) : QByteArray("no");
                socket->write((known ? "HTTP/1.1 200 OK\r\n" : "HTTP/1.1 404 Not Found\r\n") + QByteArray("Connection: close\r\nContent-Length: ") + QByteArray::number(body.size()) + "\r\n\r\n" + body);
                socket->disconnectFromHost();
            });
            connect(socket, &QTcpSocket::disconnected, socket, &QObject::deleteLater);
        });
        QVERIFY(m_server.listen(QHostAddress::LocalHost));
    }

    void init()
    {
        m_files.clear();
        m_asked.clear();
    }

    void candidates()
    {
        const QByteArray html = "<html><head><link rel='stylesheet' href='/a.css'><LINK REL=\"shortcut icon\" href=\"/small.ico\">"
                                "<link rel=icon sizes=32x32 href=/32.png><link rel=\"icon\" type=\"image/svg+xml\" href=\"/i.svg\" sizes=\"any\">"
                                "<link rel=\"icon\" sizes=\"512x512\" href=\"//cdn.example.com/512.png?a=1&amp;b=2\"><link href=\"touch.png\" rel=\"apple-touch-icon\">"
                                "<link rel=\"icon\" sizes=\"256x256\" href=\"http://example.com/plain.png\"><link rel=\"icon\" href=\"file:///etc/passwd\"><link rel=\"icon\" href=\"data:image/png;base64,AA\">"
                                "<link rel=\"mask-icon\" href=\"/mask.png\">";
        QStringList urls;
        for (const SiteIcon::Candidate &c : SiteIcon::candidates(html, QUrl(QStringLiteral("https://example.com/")))) {
            urls.append(c.url.toString());
        }
        QCOMPARE(urls, QStringList({QStringLiteral("https://example.com/touch.png"), QStringLiteral("https://cdn.example.com/512.png?a=1&b=2"), QStringLiteral("https://example.com/32.png"), QStringLiteral("https://example.com/small.ico")}));
    }

    void largeIconFills()
    {
        m_files.insert("/", "<link rel=icon href=/16.png sizes=16x16><link rel=icon href=/192.png sizes=192x192>");
        m_files.insert("/16.png", png(16, Qt::red));
        m_files.insert("/192.png", png(192, Qt::blue));
        m_files.insert("/favicon.ico", png(16, Qt::red, "ICO"));
        const QImage icon = fetched();
        QCOMPARE(icon.size(), QSize(256, 256));
        QCOMPARE(icon.pixelColor(128, 3), QColor(Qt::blue));
        QCOMPARE(icon.pixelColor(252, 128), QColor(Qt::blue));
        // Filled to the corners, so they are rounded.
        QCOMPARE(icon.pixelColor(2, 2).alpha(), 0);
        // The front page and the icon, never the link itself.
        QCOMPARE(m_asked, QList<QByteArray>({"/", "/192.png"}));
    }

    void smallIconGoesOnAPage()
    {
        m_files.insert("/favicon.ico", png(16, Qt::red, "ICO"));
        const QImage icon = fetched();
        QCOMPARE(icon.size(), QSize(256, 256));
        QCOMPARE(icon.pixelColor(2, 128).alpha(), 0);
        QCOMPARE(icon.pixelColor(128, 148), QColor(Qt::red));
        QVERIFY(icon.pixelColor(50, 230).lightness() > 240);
        const QByteArray save = qgetenv("PRISMOS_TEST_SAVE");
        if (!save.isEmpty()) {
            icon.save(QString::fromLocal8Bit(save));
        }
    }

    void brokenOnesArePassedOver()
    {
        m_files.insert("/", "<link rel=icon href=/gone.png sizes=192x192><link rel=apple-touch-icon href=/text.png>");
        m_files.insert("/text.png", "<html>not a picture</html>");
        m_files.insert("/favicon.ico", png(64, Qt::green, "ICO"));
        QCOMPARE(fetched().pixelColor(128, 3), QColor(Qt::green));
    }

    void nothingFound()
    {
        QVERIFY(fetched().isNull());
    }

    void tooMuch()
    {
        m_files.insert("/", "<link rel=icon href=/192.png sizes=192x192>" + QByteArray(3 * 1024 * 1024, ' '));
        m_files.insert("/192.png", png(192, Qt::blue) + QByteArray(3 * 1024 * 1024, ' '));
        m_files.insert("/favicon.ico", png(64, Qt::green, "ICO"));
        QCOMPARE(fetched().pixelColor(128, 3), QColor(Qt::green));
    }

    // The shortcut written by a drop takes the icon; one changed since does not.
    void shortcutTakesIt()
    {
        m_files.insert("/", "<link rel=icon href=/192.png sizes=192x192>");
        m_files.insert("/192.png", png(192, Qt::blue));
        const WebLinks::Link link{site(QStringLiteral("/")), QStringLiteral("Taken")};
        const QString file = QDir::homePath() + QStringLiteral("/Taken.desktop");
        const auto content = [&] {
            QFile in(file);
            return in.open(QIODevice::ReadOnly) ? in.readAll() : QByteArray();
        };
        const auto put = [&](const QByteArray &data) {
            QFile out(file);
            QVERIFY(out.open(QIODevice::WriteOnly));
            out.write(data);
        };
        put(WebLinks::desktopEntry(link));
        WebLinks::fetchIcon(link, file);
        QTRY_VERIFY_WITH_TIMEOUT(content().contains("/prismos/favicons/127.0.0.1.png"), 20000);
        const QByteArray own = WebLinks::desktopEntry(link, QStringLiteral("star"));
        put(own);
        m_asked.clear();
        WebLinks::fetchIcon(link, file);
        QTRY_COMPARE_WITH_TIMEOUT(m_asked.size(), 2, 20000);
        QTest::qWait(500);
        QCOMPARE(content(), own);
    }

    // A .url or .desktop file someone else made, seen or copied; only a link
    // that is dropped asks the site.
    void onlyADropAsks()
    {
        const QString dir = QDir::homePath() + QStringLiteral("/Downloads");
        QVERIFY(QDir().mkpath(dir));
        const QByteArray address = site(QStringLiteral("/seen")).toEncoded();
        const QHash<QString, QByteArray> files{
            {QStringLiteral("page.url"), "[InternetShortcut]\r\nURL=" + address + "\r\nIconFile=" + address + ".ico\r\nIconIndex=0\r\n"},
            {QStringLiteral("page.desktop"), "[Desktop Entry]\nType=Link\nName=Page\nURL=" + address + "\nIcon=" + address + ".png\n"},
        };
        for (auto it = files.cbegin(); it != files.cend(); ++it) {
            QFile out(dir + QLatin1Char('/') + it.key());
            QVERIFY(out.open(QIODevice::WriteOnly));
            out.write(it.value());
        }
        FolderModel model;
        model.openUrl(QUrl::fromLocalFile(dir));
        QTRY_COMPARE(model.rowCount(), 2);
        const QHash<int, QByteArray> roles = model.roleNames();
        for (int row = 0; row < model.rowCount(); ++row) {
            for (auto it = roles.cbegin(); it != roles.cend(); ++it) {
                model.data(model.index(row), it.key());
            }
        }
        QTest::qWait(1000);
        QVERIFY(m_asked.isEmpty());

        FileOps *ops = FileOps::instance();
        ops->createShortcuts({QUrl::fromLocalFile(dir + QStringLiteral("/page.url")), QUrl::fromLocalFile(dir + QStringLiteral("/page.desktop"))});
        QTRY_COMPARE(model.rowCount(), 4);
        QTest::qWait(1000);
        QVERIFY(m_asked.isEmpty());

        QVERIFY(ops->dropWeb({{QStringLiteral("text/uri-list"), site(QStringLiteral("/dropped")).toEncoded() + "\r\n"}}, QUrl::fromLocalFile(dir)));
        QTRY_COMPARE_WITH_TIMEOUT(m_asked, QList<QByteArray>({"/", "/favicon.ico"}), 20000);
    }
};

int main(int argc, char **argv)
{
    QTemporaryDir home;
    qputenv("HOME", home.path().toUtf8());
    for (const char *name : {"XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME"}) {
        qputenv(name, (home.path() + QLatin1String("/.") + QLatin1String(name)).toUtf8());
    }
    qputenv("QT_QPA_PLATFORM", "offscreen");
    QApplication app(argc, argv);
    SiteIconTest test;
    return QTest::qExec(&test, argc, argv);
}

#include "siteicon_test.moc"
