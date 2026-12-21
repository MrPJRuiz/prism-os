#pragma once

#include <QObject>
#include <QUrl>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// Each tools page owns its own asynchronous probe. No polling on other pages.
class HardwareTools : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QVariantMap data READ data NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(QString message READ message NOTIFY changed)

public:
    using QObject::QObject;
    QVariantMap data() const { return m_data; }
    bool busy() const { return m_busy; }
    QString message() const { return m_message; }
    Q_INVOKABLE void run(const QString &area, const QString &action = {}, const QString &target = {}, const QString &value = {});
    Q_INVOKABLE void saveReport(const QUrl &url);
    Q_INVOKABLE void copyOptions(const QString &text);

Q_SIGNALS:
    void changed();

private:
    QVariantMap m_data;
    QString m_message;
    bool m_busy = false;
};
