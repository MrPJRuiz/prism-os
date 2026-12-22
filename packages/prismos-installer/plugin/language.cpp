#include "language.h"

#include <QAbstractItemModel>
#include <QApplication>
#include <QFile>
#include <QLibraryInfo>
#include <QLocale>
#include <QQuickWidget>
#include <QTranslator>
#include <QtEndian>

static const QString languagesFile = QStringLiteral("/usr/share/prismos-live/languages");
static const QString prismosTranslations = QStringLiteral("/usr/share/prismos/translations");

Language::Language()
{
    QFile file(qEnvironmentVariable("PRISMOS_LANGUAGES", languagesFile));
    if (!file.open(QIODevice::ReadOnly))
        return;
    for (const QByteArray &line : file.readAll().split('\n')) {
        const QStringList f = QString::fromUtf8(line).split(u'\t');
        if (line.startsWith('#') || f.size() < 4)
            continue;
        // "us,in:tel": the keyboard for the language is the last one (us is
        // there for typing in Latin letters), with its variant after a colon.
        // Calamares adds the Latin one itself.
        const QStringList keys = f[1].section(u',', -1).split(u':');
        m_available.append(QVariantMap{{QStringLiteral("code"), f[0]},
                                       {QStringLiteral("name"), f[2]},
                                       {QStringLiteral("english"), f[3]},
                                       {QStringLiteral("layout"), keys.value(0)},
                                       {QStringLiteral("variant"), keys.value(1)}});
    }
}

Language *Language::instance()
{
    static Language *s = new Language;
    return s;
}

Language *Language::create(QQmlEngine *, QJSEngine *)
{
    Language *s = instance();
    QJSEngine::setObjectOwnership(s, QJSEngine::CppOwnership);
    return s;
}

static QAbstractItemModel *languagesOf(QObject *welcome)
{
    return welcome ? qvariant_cast<QAbstractItemModel *>(welcome->property("languagesModel")) : nullptr;
}

/* Calamares names some languages with their country (cs_CZ) and others
 * without (de), so an exact match counts first and the bare language next. */
int Language::rowFor(const QString &code) const
{
    const QAbstractItemModel *model = languagesOf(m_welcome);
    if (!model)
        return -1;
    const int idRole = model->roleNames().key("id", -1);
    if (idRole < 0)
        return -1;
    for (const QString &wanted : {code, code.section(u'_', 0, 0)}) {
        for (int row = 0; row < model->rowCount(); ++row) {
            if (model->index(row, 0).data(idRole).toString() == wanted)
                return row;
        }
    }
    return -1;
}

void Language::setWelcome(QObject *welcome)
{
    if (m_welcome == welcome || !welcome)
        return;
    m_welcome = welcome;
    m_available.removeIf([this](const QVariant &entry) {
        return rowFor(entry.toMap().value(QStringLiteral("code")).toString()) < 0;
    });
    connect(welcome, SIGNAL(localeIndexChanged(int)), this, SLOT(apply()));
    // The session's own locale: the start-up menu's, unless someone changed
    // it in Settings while trying Prism OS.
    m_code = qEnvironmentVariable("LANG").section(u'.', 0, 0);
    Q_EMIT ready();
    apply();
}

void Language::pick(const QString &code)
{
    const int row = rowFor(code);
    if (row < 0 || code == m_code)
        return;
    m_code = code;
    // One Calamares language can serve two of the list's; it says nothing
    // then, and the locale and keyboard still have to follow.
    if (m_welcome->property("localeIndex").toInt() == row)
        apply();
    else
        m_welcome->setProperty("localeIndex", row);
}

void Language::apply()
{
    const auto named = [this](const QString &code, bool whole) {
        for (const QVariant &entry : std::as_const(m_available)) {
            const QString known = entry.toMap().value(QStringLiteral("code")).toString();
            if (whole ? known == code : known.section(u'_', 0, 0) == code.section(u'_', 0, 0))
                return entry.toMap();
        }
        return QVariantMap();
    };
    m_current = named(m_code, true);
    if (m_current.isEmpty()) {
        m_current = named(m_code, false);
        m_code.clear();
    }
    if (m_current.isEmpty())
        m_current = named(QStringLiteral("en_GB"), true);

    loadCatalogues();
    // Calamares only does this for the slideshow. Every page and panel has a
    // view, and an engine, of its own.
    const QWidgetList widgets = QApplication::allWidgets();
    for (QWidget *widget : widgets) {
        if (auto *view = qobject_cast<QQuickWidget *>(widget))
            view->engine()->retranslate();
    }
    Q_EMIT changed();
}

/* The names of keyboard layouts come translated with xkeyboard-config, as a
 * gettext catalogue. Read directly: gettext itself goes by environment
 * variables, which every program the installer runs would then inherit. */
static QHash<QString, QString> readCatalogue(const QString &path)
{
    QHash<QString, QString> out;
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return out;
    const QByteArray data = file.readAll();
    const auto word = [&data](quint64 at) -> quint32 {
        return at + 4 <= quint64(data.size()) ? qFromLittleEndian<quint32>(data.constData() + at) : 0;
    };
    if (word(0) != 0x950412de)
        return out;
    const auto string = [&](quint64 table, quint32 i) {
        return QString::fromUtf8(data.mid(word(table + 8 * quint64(i) + 4), word(table + 8 * quint64(i))));
    };
    const quint32 count = qMin<quint32>(word(8), quint32(data.size() / 16));
    for (quint32 i = 0; i < count; ++i)
        out.insert(string(word(12), i), string(word(16), i));
    return out;
}

void Language::loadCatalogues()
{
    qDeleteAll(m_loaded);
    m_loaded.clear();
    // PrismOS.UI loads the catalogues of the session's language when it
    // starts and never again; they would win over any picked later.
    const auto others = qApp->findChildren<QTranslator *>(Qt::FindDirectChildrenOnly);
    for (QTranslator *translator : others) {
        if (translator->filePath().startsWith(prismosTranslations))
            delete translator;
    }
    m_layoutNames.clear();

    const QLocale locale;
    if (locale.language() == QLocale::English)
        return;
    const auto load = [&](const QString &name, const QString &folder) {
        auto *translator = new QTranslator(qApp);
        if (translator->load(locale, name, QStringLiteral("_"), folder)) {
            QCoreApplication::installTranslator(translator);
            m_loaded.append(translator);
        } else {
            delete translator;
        }
    };
    load(QStringLiteral("prismos-ui"), prismosTranslations);
    load(QStringLiteral("qtbase"), QLibraryInfo::path(QLibraryInfo::TranslationsPath));

    for (const QString &name : {m_current.value(QStringLiteral("code")).toString(), locale.name(), locale.name().section(u'_', 0, 0)}) {
        m_layoutNames = readCatalogue(QStringLiteral("/usr/share/locale/%1/LC_MESSAGES/xkeyboard-config.mo").arg(name));
        if (!m_layoutNames.isEmpty())
            break;
    }
}

QString Language::text(const QString &context, const QString &english, const QVariantList &args) const
{
    QString out = QCoreApplication::translate(context.toUtf8().constData(), english.toUtf8().constData());
    for (const QVariant &arg : args)
        out = out.arg(arg.toString());
    return out;
}

QString Language::layoutName(const QString &english) const
{
    const QString name = m_layoutNames.value(english);
    return name.isEmpty() ? english : name;
}
