#include "hardwaretools.h"

#include <QClipboard>
#include <QFile>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QProcess>
#include <QSaveFile>
#include <QTimer>
#include <QUrl>

void HardwareTools::saveReport(const QUrl &url)
{
    if (!url.isLocalFile() || m_busy || !m_data.contains("sections"))
        return;
    QSaveFile file(url.toLocalFile());
    const auto report = QJsonDocument::fromVariant(m_data).toJson();
    const bool ok = file.open(QIODevice::WriteOnly) && file.write(report) == report.size() && file.commit();
    m_message = ok ? tr("Hardware report saved.") : tr("Could not save the report. Choose a writable local folder.");
    Q_EMIT changed();
}

void HardwareTools::copyOptions(const QString &text)
{
    QGuiApplication::clipboard()->setText(text);
    m_message = tr("Copied. Paste into the game’s launch options in Steam.");
    Q_EMIT changed();
}

void HardwareTools::run(const QString &area, const QString &action, const QString &target, const QString &value)
{
    if (m_busy) {
        return;
    }
    QFile helper(area == "steam" ? QStringLiteral(":/hardware/steam_presets.py")
                                 : QStringLiteral(":/hardware/hardware_tools.py"));
    if (!helper.open(QIODevice::ReadOnly)) {
        m_message = tr("Hardware tools could not be loaded.");
        Q_EMIT changed();
        return;
    }
    m_busy = true;
    m_message.clear();
    Q_EMIT changed();
    // Apply and Restore must finish reopening Steam even when the page
    // is destroyed. Never tie the Steam client's lifetime to the page.
    const bool transaction = area == "steam" && (action == "apply" || action == "restore");
    auto *process = new QProcess(transaction ? nullptr : this);
    if (transaction) {
        connect(process, &QProcess::finished, process, &QObject::deleteLater);
    }
    process->setStandardErrorFile(QProcess::nullDevice());
    connect(process, &QProcess::errorOccurred, this, [this, process](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            process->deleteLater();
            m_busy = false;
            m_message = tr("Python 3 is required for hardware tools.");
            Q_EMIT changed();
        }
    });
    connect(process, &QProcess::finished, this, [this, process](int code, QProcess::ExitStatus status) {
        const auto result = QJsonDocument::fromJson(process->readAllStandardOutput());
        process->deleteLater();
        m_busy = false;
        if (code || status != QProcess::NormalExit || !result.isObject()) {
            m_message = tr("The hardware service did not respond. Try refreshing.");
        } else {
            m_data = result.toVariant().toMap();
            m_message = m_data.value("message").toString();
        }
        Q_EMIT changed();
    });
    QTimer::singleShot(90000, process, &QProcess::kill);
    const QString path = action == "write" ? QUrl(target).toLocalFile() : target;
    process->start("/usr/bin/python3", {"-I", "-c", QString::fromUtf8(helper.readAll()), area, action, path, value});
}
