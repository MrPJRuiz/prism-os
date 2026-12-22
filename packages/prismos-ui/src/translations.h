#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QString>

// The display language of this program. Every program starts in the one the
// session has; only the sign-in screen changes it, as it runs as the sddm
// user and speaks the language of whichever account is chosen.
class Translations : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit Translations(QObject *parent = nullptr);

    // The language greeter-access noted for this account, in the sign-in
    // screen's own prismosrc [Languages]; the PC's own for an account that
    // never chose one, or none at all.
    Q_INVOKABLE void useAccount(const QString &user);

private:
    QString m_shown;
};
