#pragma once

#include <QObject>

// The notification that a network this PC joined gives it no address, with
// Try again. Said once for each connection, again only after Try again in
// it did not help, and taken away once the network works. What is wrong
// and the words come from PrismOS.UI's NetworkAddress.
class NetworkNotice : public QObject
{
    Q_OBJECT

public:
    explicit NetworkNotice(QObject *address, QObject *parent = nullptr);

private Q_SLOTS:
    void update();
    void actionInvoked(uint id, const QString &key);
    void closed(uint id, uint reason);

private:
    void show(const QString &problem);

    QObject *m_address;
    QString m_saidFile;
    QString m_said;
    uint m_id = 0;
    bool m_asked = false;
};
