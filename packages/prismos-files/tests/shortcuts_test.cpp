#include "shortcuts.h"
#include "desktopexec.h"

#include <KIO/DesktopExecParser>
#include <QDir>
#include <QFile>
#include <QImage>
#include <QMimeData>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QTest>

#include <unistd.h>

using Shortcuts::Error;

class ShortcutsTest : public QObject
{
    Q_OBJECT

private:
    QTemporaryDir m_dir;

    QString write(const QString &name, const QByteArray &data, bool program = false)
    {
        const QString path = m_dir.filePath(name);
        QDir().mkpath(QFileInfo(path).path());
        QFile file(path);
        if (!file.open(QIODevice::WriteOnly)) {
            qFatal("cannot write a test file");
        }
        file.write(data);
        file.close();
        file.setPermissions(program ? QFile::Permissions(0x7755) : QFile::Permissions(0x6644));
        return path;
    }

private Q_SLOTS:
    void initTestCase()
    {
        QVERIFY(m_dir.isValid());
        const QByteArray path = m_dir.filePath(QStringLiteral("bin")).toLocal8Bit() + ':' + qgetenv("PATH");
        qputenv("PATH", path);
        qputenv("HOME", m_dir.path().toLocal8Bit());
        write(QStringLiteral("bin/wildtool"), "#!/bin/sh\n", true);
        write(QStringLiteral("bin/tool3.13"), "#!/bin/sh\n", true);
        write(QStringLiteral("My Games/run me.sh"), "#!/bin/sh\n", true);
        write(QStringLiteral("Budget 2026.txt"), "text");
    }

    void typedAddresses_data()
    {
        QTest::addColumn<QString>("typed");
        QTest::addColumn<QString>("url");
        QTest::addColumn<QString>("name");
        QTest::newRow("https") << "https://www.example.com/a?b=c#d" << "https://www.example.com/a?b=c#d" << "example.com";
        QTest::newRow("no scheme") << "www.example.com" << "https://www.example.com" << "example.com";
        QTest::newRow("no www") << " example.com/page " << "https://example.com/page" << "example.com";
        QTest::newRow("quoted") << "\"http://example.com\"" << "http://example.com" << "example.com";
        QTest::newRow("port") << "nas.lan:8080/ui" << "https://nas.lan:8080/ui" << "nas.lan";
        QTest::newRow("address and port") << "192.168.1.1:81" << "https://192.168.1.1:81" << "192.168.1.1";
        QTest::newRow("localhost") << "localhost:3000" << "http://localhost:3000" << "localhost";
        QTest::newRow("mail") << "mailto:sam@example.com" << "mailto:sam@example.com" << "sam@example.com";
        QTest::newRow("mail with subject") << "mailto:sam@example.com?subject=Hi there" << "mailto:sam@example.com?subject=Hi%20there" << "sam@example.com";
        QTest::newRow("steam") << "steam://rungameid/1091500" << "steam://rungameid/1091500" << "rungameid";
        QTest::newRow("windows share") << "\\\\nas\\films\\new" << "smb://nas/films/new" << "nas";
    }
    void typedAddresses()
    {
        QFETCH(QString, typed);
        QFETCH(QString, url);
        QFETCH(QString, name);
        const auto target = Shortcuts::resolve(typed);
        QCOMPARE(target.error, Error::None);
        QCOMPARE(target.url.toString(QUrl::FullyEncoded), url);
        QCOMPARE(target.name, name);
        QVERIFY(target.argv.isEmpty());
        QVERIFY(!target.trusted);
    }

    void refused_data()
    {
        QTest::addColumn<QString>("typed");
        QTest::addColumn<int>("error");
        QTest::newRow("nothing") << "  " << int(Error::Empty);
        QTest::newRow("empty quotes") << "\"\"" << int(Error::Empty);
        QTest::newRow("no such path") << "/no/such/place" << int(Error::Missing);
        QTest::newRow("no such program") << "/no/such/program --now" << int(Error::Missing);
        QTest::newRow("no such file address") << "file:///no/such/place" << int(Error::Missing);
        QTest::newRow("word") << "nosuchcommandhere" << int(Error::Unknown);
        QTest::newRow("words") << "nosuchcommandhere at all" << int(Error::Unknown);
        QTest::newRow("script") << "javascript:alert(1)" << int(Error::Unknown);
        QTest::newRow("data") << "data:text/html,hello" << int(Error::Unknown);
        QTest::newRow("mail to nobody") << "mailto:" << int(Error::Unknown);
        QTest::newRow("two lines") << "wildtool\nExec=evil" << int(Error::Unknown);
        QTest::newRow("open quote") << "wildtool \"one" << int(Error::Unknown);
    }
    void refused()
    {
        QFETCH(QString, typed);
        QFETCH(int, error);
        QCOMPARE(int(Shortcuts::resolve(typed).error), error);
    }

    void paths()
    {
        const QString file = m_dir.filePath(QStringLiteral("Budget 2026.txt"));
        for (const QString &typed : {file, QLatin1Char('"') + file + QLatin1Char('"'), QStringLiteral("~/Budget 2026.txt"), QUrl::fromLocalFile(file).toString()}) {
            const auto target = Shortcuts::resolve(typed);
            QCOMPARE(target.error, Error::None);
            QCOMPARE(target.url, QUrl::fromLocalFile(file));
            QCOMPARE(target.name, QStringLiteral("Budget 2026"));
        }
        const auto folder = Shortcuts::resolve(QStringLiteral("~/My Games/"));
        QCOMPARE(folder.url.adjusted(QUrl::StripTrailingSlash), QUrl::fromLocalFile(m_dir.filePath(QStringLiteral("My Games"))));
        QCOMPARE(folder.name, QStringLiteral("My Games"));
    }

    // A program someone downloaded stays a link, which asks before it runs.
    void downloadedProgramStaysALink()
    {
        const QString path = m_dir.filePath(QStringLiteral("My Games/run me.sh"));
        const auto target = Shortcuts::resolve(path);
        QCOMPARE(target.url, QUrl::fromLocalFile(path));
        QVERIFY(target.argv.isEmpty());
        QVERIFY(!target.trusted);
    }

    void commands()
    {
        auto target = Shortcuts::resolve(QStringLiteral("wildtool --title \"Two words\" ~/x https://example.com"));
        QCOMPARE(target.error, Error::None);
        QCOMPARE(target.argv, (QStringList{m_dir.filePath(QStringLiteral("bin/wildtool")), QStringLiteral("--title"), QStringLiteral("Two words"),
                                           m_dir.filePath(QStringLiteral("x")), QStringLiteral("https://example.com")}));
        QCOMPARE(target.name, QStringLiteral("wildtool"));
        QVERIFY(target.trusted);
        // A dot in a program's name does not make it a web address.
        QCOMPARE(Shortcuts::resolve(QStringLiteral("tool3.13")).argv.size(), 1);
        target = Shortcuts::resolve(QStringLiteral("\"~/My Games/run me.sh\" --fast"));
        QCOMPARE(target.error, Error::None);
        const QString path = m_dir.filePath(QStringLiteral("My Games/run me.sh"));
        QCOMPARE(target.argv, (QStringList{path, QStringLiteral("--fast")}));
        target = Shortcuts::resolve(QLatin1Char('"') + path + QLatin1String("\" \"--fast now\""));
        QCOMPARE(target.argv, (QStringList{path, QStringLiteral("--fast now")}));
        QCOMPARE(target.workdir, m_dir.filePath(QStringLiteral("My Games")));
        QVERIFY(target.terminal);
        // Nothing is run or expanded.
        target = Shortcuts::resolve(QStringLiteral("wildtool $(id) `id` ; id | id"));
        QCOMPARE(target.argv.mid(1), (QStringList{QStringLiteral("$(id)"), QStringLiteral("`id`"), QStringLiteral(";"), QStringLiteral("id"), QStringLiteral("|"), QStringLiteral("id")}));
    }

    void execReadsBack_data()
    {
        QTest::addColumn<QStringList>("arguments");
        QTest::newRow("plain") << QStringList{QStringLiteral("--a=b"), QStringLiteral("x")};
        QTest::newRow("spaces") << QStringList{QStringLiteral("two words"), QString()};
        QTest::newRow("quotes") << QStringList{QStringLiteral("say \"hi\""), QStringLiteral("it's")};
        QTest::newRow("backslash") << QStringList{QStringLiteral("C:\\new\\table"), QStringLiteral("end\\")};
        QTest::newRow("dollar") << QStringList{QStringLiteral("$HOME"), QStringLiteral("$(id)"), QStringLiteral("`id`")};
        QTest::newRow("shell") << QStringList{QStringLiteral(";"), QStringLiteral("a|b"), QStringLiteral("&&"), QStringLiteral(">x"), QStringLiteral("*"), QStringLiteral("#c")};
        QTest::newRow("percent") << QStringList{QStringLiteral("100%"), QStringLiteral("%f"), QStringLiteral("a %u b"), QStringLiteral("%%")};
        QTest::newRow("tilde") << QStringList{QStringLiteral("~"), QStringLiteral("~/x")};
        QTest::newRow("accents") << QStringList{QStringLiteral("Größe é 日本")};
    }
    // What KDE starts from the written file is what was typed, word for word.
    void execReadsBack()
    {
        QFETCH(QStringList, arguments);
        const QString program = m_dir.filePath(QStringLiteral("bin/wildtool"));
        Shortcuts::Target target = Shortcuts::forProgram(program, arguments);
        target.terminal = false;
        const QString path = write(QStringLiteral("made.desktop"), Shortcuts::entry(target, QStringLiteral("Made")), true);
        const KService service(path);
        QVERIFY(service.isValid());
        KIO::DesktopExecParser parser(service, {});
        QCOMPARE(parser.resultingArguments(), QStringList{program} + arguments);
        // Nor does it need the reading kept for shortcuts KDE cannot start.
        QVERIFY(DesktopExec::lenient(path).argv.isEmpty());
        const KDesktopFile desktop(path);
        QVERIFY(desktop.hasApplicationType());
        QCOMPARE(desktop.readName(), QStringLiteral("Made"));
        QCOMPARE(desktop.desktopGroup().readEntry("Path"), m_dir.filePath(QStringLiteral("bin")));
    }

    void namesCannotAddKeys()
    {
        Shortcuts::Target target;
        target.url = QUrl(QStringLiteral("https://example.com/a b"));
        const QByteArray data = Shortcuts::entry(target, QStringLiteral("A\nExec=evil \\n"));
        QVERIFY(!data.contains("\nExec"));
        const KDesktopFile desktop(write(QStringLiteral("name.desktop"), data));
        QCOMPARE(desktop.readName(), QStringLiteral("A Exec=evil \\n"));
        QCOMPARE(desktop.readUrl(), QStringLiteral("https://example.com/a%20b"));
    }

    void renamedKeepsTheRest()
    {
        const QByteArray data = "# comment\n[Desktop Entry]\nType=Application\nName=Old\nName[fr]=Vieux\nNameless=1\nDBusActivatable=true\n"
                                "Exec=bash -c \"echo \\\\\"x\\\\\"\"\nActions=a;\n\n[Desktop Action a]\nName=Act\nExec=x\n";
        QCOMPARE(Shortcuts::renamed(data, QStringLiteral("New")),
                 QByteArray("# comment\n[Desktop Entry]\nName=New\nType=Application\nNameless=1\n"
                            "Exec=bash -c \"echo \\\\\"x\\\\\"\"\nActions=a;\n\n[Desktop Action a]\nName=Act\nExec=x\n"));
    }

    // A shortcut to a downloaded shortcut must go on asking.
    void copyTrust()
    {
        const QByteArray data = "[Desktop Entry]\nType=Application\nName=App\nExec=wildtool\n";
        const QString plain = write(QStringLiteral("Downloads/plain.desktop"), data);
        const QString marked = write(QStringLiteral("Downloads/marked.desktop"), data, true);
        // KDE trusts whatever root owns, and package builds run as root.
        if (::geteuid() == 0) {
            QCOMPARE(::chown(QFile::encodeName(plain).constData(), 65534, 65534), 0);
        }
        QCOMPARE(Shortcuts::resolve(plain).copyOf, plain);
        QVERIFY(!Shortcuts::resolve(plain).trusted);
        QVERIFY(Shortcuts::resolve(marked).trusted);
        QCOMPARE(Shortcuts::resolve(marked).name, QStringLiteral("App"));
    }

    void fileNames()
    {
        QCOMPARE(Shortcuts::fileBase(QStringLiteral("AC/DC - Shortcut")), QStringLiteral("AC-DC - Shortcut"));
        QCOMPARE(Shortcuts::fileBase(QStringLiteral(".bashrc - Shortcut")), QStringLiteral("bashrc - Shortcut"));
        QCOMPARE(Shortcuts::fileBase(QStringLiteral("..")), QString());
        QVERIFY(Shortcuts::fileBase(QString(200, QChar(0x65E5))).toUtf8().size() <= 220);
        QVERIFY(QString::fromUtf8(Shortcuts::fileBase(QString::fromUcs4(U"\U0001F600").repeated(100)).toUtf8()).endsWith(QString::fromUcs4(U"\U0001F600")));
    }

    void followsLinks()
    {
        const QUrl file = QUrl::fromLocalFile(m_dir.filePath(QStringLiteral("Budget 2026.txt")));
        Shortcuts::Target target;
        target.url = file;
        const QUrl one = QUrl::fromLocalFile(write(QStringLiteral("one.desktop"), Shortcuts::entry(target, QStringLiteral("One"))));
        target.url = one;
        const QUrl two = QUrl::fromLocalFile(write(QStringLiteral("two.desktop"), Shortcuts::entry(target, QStringLiteral("Two"))));
        QCOMPARE(Shortcuts::follow(two), file);
        QCOMPARE(Shortcuts::follow(file), file);
        target.url = QUrl(QStringLiteral("https://example.com"));
        const QUrl web = QUrl::fromLocalFile(write(QStringLiteral("web.desktop"), Shortcuts::entry(target, QStringLiteral("Web"))));
        QCOMPARE(Shortcuts::follow(web), web);
        target.url = QUrl::fromLocalFile(m_dir.filePath(QStringLiteral("self.desktop")));
        const QUrl self = QUrl::fromLocalFile(write(QStringLiteral("self.desktop"), Shortcuts::entry(target, QStringLiteral("Self"))));
        QCOMPARE(Shortcuts::follow(self), self);
    }

    void clipboardText_data()
    {
        QTest::addColumn<QString>("text");
        QTest::addColumn<QString>("url");
        QTest::newRow("address") << "https://example.com/a\n" << "https://example.com/a";
        QTest::newRow("www") << "www.example.com" << "https://www.example.com";
        QTest::newRow("picture address") << "https://example.com/cat.png" << "https://example.com/cat.png";
        QTest::newRow("two") << "https://example.com\nhttps://example.org" << QString();
        QTest::newRow("in a sentence") << "see https://example.com" << QString();
        QTest::newRow("file name") << "notes.txt" << QString();
        QTest::newRow("mail") << "mailto:sam@example.com" << QString();
        QTest::newRow("path") << "/etc/hosts" << QString();
        QTest::newRow("words") << "hello" << QString();
    }
    void clipboardText()
    {
        QFETCH(QString, text);
        QFETCH(QString, url);
        QMimeData data;
        data.setText(text);
        QCOMPARE(Shortcuts::webLink(&data).url.toString(), url);
    }

    void clipboardKinds()
    {
        QMimeData files;
        files.setUrls({QUrl::fromLocalFile(QStringLiteral("/etc/hosts"))});
        QVERIFY(Shortcuts::webLink(&files).url.isEmpty());
        QString text;
        Shortcuts::location(&files, &text);
        QCOMPARE(text, QStringLiteral("/etc/hosts"));

        QMimeData image;
        image.setImageData(QImage(2, 2, QImage::Format_RGB32));
        image.setText(QStringLiteral("https://example.com"));
        QVERIFY(Shortcuts::webLink(&image).url.isEmpty());

        QMimeData secret;
        secret.setText(QStringLiteral("https://example.com"));
        secret.setData(QStringLiteral("x-kde-passwordManagerHint"), "secret");
        QVERIFY(Shortcuts::webLink(&secret).url.isEmpty());

        // Firefox's Copy link carries the page's title.
        QMimeData titled;
        titled.setText(QStringLiteral("https://example.com/a"));
        titled.setData(QStringLiteral("text/x-moz-url"), "https://example.com/a\nAn example");
        QCOMPARE(Shortcuts::webLink(&titled).title, QStringLiteral("An example"));

        QMimeData path;
        path.setText(QStringLiteral("\"/etc/hosts\""));
        text.clear();
        Shortcuts::location(&path, &text);
        QCOMPARE(text, QStringLiteral("\"/etc/hosts\""));
        QMimeData words;
        words.setText(QStringLiteral("wildtool --now"));
        text.clear();
        Shortcuts::location(&words, &text);
        QVERIFY(text.isEmpty());
    }

    // The desktop makes its shortcuts with the same code.
    void sameInBothPackages()
    {
        for (const char *name : {"shortcuts.h", "weblinks.h", "dropmenu.h"}) {
            QFile here(QStringLiteral(SOURCE_DIR "/src/") + QLatin1String(name));
            QFile there(QStringLiteral(SOURCE_DIR "/../prismos-desktop-view/src/") + QLatin1String(name));
            if (!there.exists()) {
                QSKIP("prismos-desktop-view is not beside this package");
            }
            QVERIFY(here.open(QIODevice::ReadOnly) && there.open(QIODevice::ReadOnly));
            QCOMPARE(there.readAll(), here.readAll());
        }
    }
};

QTEST_GUILESS_MAIN(ShortcutsTest)
#include "shortcuts_test.moc"
