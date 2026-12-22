#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QString>

// Secure Boot's key for the drivers built on this PC, as driver-key last
// left it: the code the firmware's blue screen asks for at the next restart,
// and what became of the last request. The files are there only until the
// key is trusted.
class DriverKey : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    // Empty when nothing waits to be approved.
    Q_PROPERTY(QString code READ code NOTIFY changed)
    // "missed" (the blue screen went by without the key being approved),
    // "unseen" (it never ran), "refused" (the firmware did not take the
    // request, so there is no code), or empty.
    Q_PROPERTY(QString result READ result NOTIFY changed)
    // The restarts gone by without the key being approved.
    Q_PROPERTY(int tries READ tries NOTIFY changed)
    Q_PROPERTY(bool waiting READ waiting NOTIFY changed)

public:
    explicit DriverKey(QObject *parent = nullptr);

    QString code() const { return m_code; }
    QString result() const { return m_result; }
    int tries() const { return m_tries; }
    bool waiting() const { return !m_code.isEmpty() || !m_result.isEmpty(); }

    Q_INVOKABLE void refresh();

Q_SIGNALS:
    void changed();

private:
    QString m_code;
    QString m_result;
    int m_tries = 0;
};
