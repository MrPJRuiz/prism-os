#include "wallpaperpair.h"

#include <QFile>
#include <QJSEngine>
#include <QStandardPaths>
#include <QTest>

// The Plasma script that swaps the wallpaper, run against stand-in desktops,
// and the pair as it is kept in prismosrc.
class WallpaperPairTest : public QObject
{
    Q_OBJECT

private:
    const WallpaperPair::Pair m_pair{true, QStringLiteral("/usr/share/wallpapers/Day"), QStringLiteral("/home/sam/Night's 100%1 #2.jpg"), true};

    // desktops is a JS list of [plugin, image]; the result is the same list
    // afterwards, then what the script printed.
    QString run(const QString &desktops, bool toLight, bool leaving, const QString &plugin = {})
    {
        QJSEngine engine;
        const QJSValue setup = engine.evaluate(QStringLiteral(R"js(
var printed = '';
function print(text) { printed += text; }
var list = %1.map(function (entry) {
    return {
        wallpaperPlugin: entry[0],
        currentConfigGroup: [],
        config: { 'org.kde.image': entry[1] },
        readConfig: function (key) { return this.config[this.currentConfigGroup[1]]; },
        writeConfig: function (key, value) { this.config[this.currentConfigGroup[1]] = value; },
        reloadConfig: function () {}
    };
});
function desktops() { return list; })js").arg(desktops));
        if (setup.isError()) {
            return setup.toString();
        }
        const QJSValue result = engine.evaluate(WallpaperPair::switchScript(m_pair, toLight, leaving, plugin));
        if (result.isError()) {
            return result.toString();
        }
        return engine.evaluate(QStringLiteral("list.map(function (d) { return d.wallpaperPlugin + '=' + d.config[d.wallpaperPlugin]; }).join('|') + '|' + printed"))
            .toString();
    }

private Q_SLOTS:
    void initTestCase()
    {
        QStandardPaths::setTestModeEnabled(true);
        QFile::remove(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/prismosrc"));
    }

    void swaps()
    {
        const QString night = QStringLiteral("org.kde.image=file:///home/sam/Night's 100%251 %232.jpg");
        const QString day = QStringLiteral("org.kde.image=file:///usr/share/wallpapers/Day");
        QCOMPARE(run(QStringLiteral("[['org.kde.image', 'file:///usr/share/wallpapers/Day/']]"), false, true), night + QStringLiteral("|1 "));
        QCOMPARE(run(QStringLiteral("[['org.kde.image', \"file:///home/sam/Night's 100%251 %232.jpg\"]]"), true, true), day + QStringLiteral("|1 "));
        QCOMPARE(run(QStringLiteral("[['org.kde.image', '/usr/share/wallpapers/Day/contents/images/3840x2160.jpg']]"), false, true), night + QStringLiteral("|1 "));
    }

    void severalScreens()
    {
        // The second screen has a picture of its own, the third a slideshow.
        QCOMPARE(run(QStringLiteral("[['org.kde.image', 'file:///usr/share/wallpapers/Day'], ['org.kde.image', 'file:///own.jpg'], ['org.kde.slideshow', '']]"), false, true),
                 QStringLiteral("org.kde.image=file:///home/sam/Night's 100%251 %232.jpg|org.kde.image=file:///own.jpg|org.kde.slideshow=undefined|3 "));
    }

    void pickedOutsideSettings()
    {
        const QString both = QStringLiteral("[['org.kde.image', 'file:///a%20b.jpg'], ['org.kde.image', 'file:///a%20b.jpg']]");
        QVERIFY(run(both, false, true).endsWith(QStringLiteral("Night's 100%251 %232.jpg|2 /a b.jpg")));
        // A screen arriving is not a mode being left.
        QVERIFY(run(both, false, false).endsWith(QStringLiteral("file:///a%20b.jpg|2 ")));
    }

    void livePlugin()
    {
        QCOMPARE(run(QStringLiteral("[['org.kde.image', 'file:///usr/share/wallpapers/Day']]"), false, true, QStringLiteral("org.prismos.warp")),
                 QStringLiteral("org.prismos.warp=file:///home/sam/Night's 100%251 %232.jpg|1 "));
        QCOMPARE(run(QStringLiteral("[['org.prismos.warp', 'file:///usr/share/wallpapers/Day']]"), true, false),
                 QStringLiteral("org.kde.image=file:///usr/share/wallpapers/Day|1 "));
    }

    void answers()
    {
        QString adopted = QStringLiteral("before");
        QVERIFY(!WallpaperPair::readAnswer(QString(), &adopted));
        QVERIFY(!WallpaperPair::readAnswer(QStringLiteral("0 \n"), &adopted));
        QVERIFY(WallpaperPair::readAnswer(QStringLiteral("2 \n"), &adopted));
        QCOMPARE(adopted, QString());
        QVERIFY(WallpaperPair::readAnswer(QStringLiteral("2 /a b.jpg\n"), &adopted));
        QCOMPARE(adopted, QStringLiteral("/a b.jpg"));
    }

    void keptInPrismosrc()
    {
        QVERIFY(!WallpaperPair::read().on);
        WallpaperPair::write(m_pair);
        const WallpaperPair::Pair pair = WallpaperPair::read();
        QVERIFY(pair.on);
        QVERIFY(pair.lightShown);
        QCOMPARE(pair.light, m_pair.light);
        QCOMPARE(pair.dark, m_pair.dark);
    }
};

QTEST_GUILESS_MAIN(WallpaperPairTest)
#include "wallpaperpair_test.moc"
