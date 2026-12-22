#include "pdfprinter.h"

#include <QFile>
#include <QTemporaryDir>
#include <QTest>

// The folder cups-pdf writes to, read from the files it reads.
class PdfPrinterTest : public QObject
{
    Q_OBJECT

private:
    QTemporaryDir m_dir;

    void write(const QString &name, const QByteArray &text)
    {
        QFile file(m_dir.filePath(name));
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(text);
    }

    QString folder(const QString &uri) const
    {
        return PdfPrinter::folder(uri, QStringLiteral("/home/sam"), QStringLiteral("sam"), m_dir.path());
    }

private Q_SLOTS:
    void initTestCase()
    {
        write(QStringLiteral("cups-pdf.conf"), "### Key: Out (config)\n#Out /nowhere\n\nOut ${HOME}/PDF\n#AnonDirName /var/spool\nOutExtension pdf\n");
        write(QStringLiteral("cups-pdf-work.conf"), "Out /srv/first\n  out\t/srv/scans of ${USER}/pdf/\r\n");
        write(QStringLiteral("cups-pdf-bare.conf"), "Grp lpadmin\n");
        write(QStringLiteral("cups-pdf-relative.conf"), "Out PDF\n");
    }

    void folders_data()
    {
        QTest::addColumn<QString>("uri");
        QTest::addColumn<QString>("expected");
        QTest::newRow("debian") << QStringLiteral("cups-pdf:/") << QStringLiteral("/home/sam/PDF");
        QTest::newRow("instance") << QStringLiteral("cups-pdf:/work") << QStringLiteral("/srv/scans of sam/pdf");
        QTest::newRow("no Out") << QStringLiteral("cups-pdf:/bare") << QStringLiteral("/var/spool/cups-pdf/sam");
        QTest::newRow("no file") << QStringLiteral("cups-pdf:/gone") << QStringLiteral("/var/spool/cups-pdf/sam");
        QTest::newRow("relative") << QStringLiteral("cups-pdf:/relative") << QString();
        QTest::newRow("outside") << QStringLiteral("cups-pdf:/../../tmp/x") << QString();
        QTest::newRow("real printer") << QStringLiteral("ipp://printer.local/ipp/print") << QString();
    }

    void folders()
    {
        QFETCH(QString, uri);
        QFETCH(QString, expected);
        QCOMPARE(folder(uri), expected);
    }
};

QTEST_GUILESS_MAIN(PdfPrinterTest)
#include "pdfprinter_test.moc"
