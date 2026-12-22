#include "accesscore.h"

#include <QDir>
#include <QFile>
#include <QTemporaryDir>
#include <QTest>

// Settings > Accessibility's installed pointers: Xcursor themes in the
// account's ~/.icons and ~/.local/share/icons and the system's icons are
// offered, icon themes without pointers and the ones the colour swatches
// stand for are not, and choosing one writes it where KWin reads it.
class PointerThemesTest : public QObject
{
    Q_OBJECT

private:
    QTemporaryDir root;

    void theme(const QString &dir, const QString &name, const QString &title = {}, bool cursors = true)
    {
        const QString path = root.path() + QLatin1Char('/') + dir + QLatin1Char('/') + name;
        QVERIFY(QDir().mkpath(cursors ? path + QStringLiteral("/cursors") : path));
        if (!title.isEmpty()) {
            QFile index(path + QStringLiteral("/index.theme"));
            QVERIFY(index.open(QIODevice::WriteOnly));
            index.write("[Icon Theme]\nName=" + title.toUtf8() + "\n");
        }
    }

    static QStringList values(const QVariantList &list)
    {
        QStringList out;
        for (const QVariant &v : list) {
            out.append(v.toMap().value(QStringLiteral("value")).toString());
        }
        return out;
    }

private Q_SLOTS:
    void initTestCase()
    {
        QVERIFY(root.isValid());
        qputenv("HOME", root.path().toUtf8() + "/home");
        qputenv("XDG_DATA_HOME", root.path().toUtf8() + "/home/.local/share");
        qputenv("XDG_CONFIG_HOME", root.path().toUtf8() + "/home/.config");
        qputenv("XDG_DATA_DIRS", root.path().toUtf8() + "/usr/share");
        QVERIFY(QDir().mkpath(root.path() + QStringLiteral("/home/.config")));

        theme(QStringLiteral("home/.icons"), QStringLiteral("Bibata-Modern-Classic"), QStringLiteral("Bibata Modern Classic"));
        theme(QStringLiteral("home/.local/share/icons"), QStringLiteral("capitaine-cursors"));
        theme(QStringLiteral("home/.icons"), QStringLiteral("Papirus"), QStringLiteral("Papirus"), false);
        theme(QStringLiteral("home/.icons"), QStringLiteral("PrismOS-Custom"), QStringLiteral("Your own"));
        theme(QStringLiteral("usr/share/icons"), QStringLiteral("Adwaita"), QStringLiteral("Adwaita"));
        theme(QStringLiteral("usr/share/icons"), QStringLiteral("Breeze_Light"), QStringLiteral("Breeze Light"));
        theme(QStringLiteral("usr/share/icons"), QStringLiteral("default"));
        theme(QStringLiteral("usr/share/icons"), QStringLiteral("Bibata-Modern-Classic"), QStringLiteral("Bibata system copy"));
    }

    void listed()
    {
        const QVariantList list = AccessCore::installedPointers();
        QCOMPARE(values(list),
                 QStringList({QStringLiteral("theme:Adwaita"), QStringLiteral("theme:Bibata-Modern-Classic"), QStringLiteral("theme:capitaine-cursors")}));
        QCOMPARE(list.at(1).toMap().value(QStringLiteral("text")).toString(), QStringLiteral("Bibata Modern Classic"));
        QCOMPARE(list.at(2).toMap().value(QStringLiteral("text")).toString(), QStringLiteral("capitaine-cursors"));
    }

    void chosen()
    {
        AccessCore::setPointer(QStringLiteral("theme:Bibata-Modern-Classic"), 30);
        QCOMPARE(AccessCore::pointerColour(), QStringLiteral("theme:Bibata-Modern-Classic"));
        QCOMPARE(AccessCore::pointerSize(), 30);

        AccessCore::setPointer(QStringLiteral("theme:Papirus"), 30);
        AccessCore::setPointer(QStringLiteral("theme:../.icons/Bibata-Modern-Classic"), 30);
        QCOMPARE(AccessCore::pointerColour(), QStringLiteral("theme:Bibata-Modern-Classic"));

        AccessCore::setPointer(QStringLiteral("white"), 24);
        QCOMPARE(AccessCore::pointerColour(), QStringLiteral("white"));
    }
};

QTEST_GUILESS_MAIN(PointerThemesTest)
#include "pointerthemes_test.moc"
