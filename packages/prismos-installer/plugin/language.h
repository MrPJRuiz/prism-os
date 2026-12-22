#pragma once

#include <QHash>
#include <QObject>
#include <QPointer>
#include <QQmlEngine>
#include <QVariantList>

class QTranslator;

/* The language the installer speaks, for its pages.
 *
 * Calamares does the switching: its welcome module holds the languages it
 * has and loads the catalogues for the one picked. This object is one for
 * the whole process, as Installer is, and adds what that leaves out:
 *  - the list people pick from, which is the USB start-up menu's own
 *    (prismos-live's languages file), each with its locale and keyboard,
 *  - the texts Calamares does not load: PrismOS.UI's own, Qt's, and the
 *    names of the keyboard layouts,
 *  - telling every page's QML engine to read its texts again.
 *
 * Calamares looks for the pages' own texts in branding/prismos/lang
 * (calamares-prismos_<language>.qm, made from i18n/ when the package is
 * built).
 */
class Language : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    /// [{ code, name, english, layout, variant }], in the menu's order.
    /// Empty where there is nothing to pick from.
    Q_PROPERTY(QVariantList available READ available NOTIFY ready)
    /// The locale in use, as in the list ("de_DE"), or "" when the installer
    /// was started in one the list lacks ("de_AT"), which it then keeps.
    Q_PROPERTY(QString code READ code NOTIFY changed)
    /// The list's entry for the language on screen, which "de_AT" has too.
    Q_PROPERTY(QVariantMap current READ current NOTIFY changed)

public:
    static Language *instance();
    static Language *create(QQmlEngine *, QJSEngine *);

    QVariantList available() const { return m_available; }
    QString code() const { return m_code; }
    QVariantMap current() const { return m_current; }

    /// Calamares' welcome configuration, which holds its languages.
    void setWelcome(QObject *welcome);

    Q_INVOKABLE void pick(const QString &code);
    /// A sentence kept outside the pages (check-computer's), in the
    /// language in use, with @p args in place of %1, %2...
    Q_INVOKABLE QString text(const QString &context, const QString &english, const QVariantList &args = {}) const;
    /// A keyboard layout's name, which Calamares only knows in English.
    Q_INVOKABLE QString layoutName(const QString &english) const;

Q_SIGNALS:
    void ready();
    /// After every catalogue is loaded and the pages have their new texts.
    void changed();

private Q_SLOTS:
    void apply();

private:
    Language();
    int rowFor(const QString &code) const;
    void loadCatalogues();

    QPointer<QObject> m_welcome;
    QVariantList m_available;
    QString m_code;
    QVariantMap m_current;
    QList<QTranslator *> m_loaded;
    QHash<QString, QString> m_layoutNames;
};
