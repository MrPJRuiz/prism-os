#include "config.h"

#include <KConfigGroup>
#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QFont>
#include <QFontDatabase>
#include <QRandomGenerator>
#include <QStandardPaths>

#include <unistd.h>

namespace
{
const QString general = QStringLiteral("General");
const QString profilePrefix = QStringLiteral("Profile ");

// Cascadia Mono is the Windows Terminal font, so people arriving from
// Windows see the text they know. The others are fallbacks in that order.
QString defaultFont()
{
    const QStringList families = QFontDatabase::families();
    for (const QString &f : {QStringLiteral("Cascadia Mono"), QStringLiteral("JetBrains Mono"), QStringLiteral("DejaVu Sans Mono")}) {
        if (families.contains(f)) {
            return f;
        }
    }
    return QFontDatabase::systemFont(QFontDatabase::FixedFont).family();
}

// Whether this account had Terminal while Homebrew was the default. The
// package lists the accounts on a PC it is updated on; the settings and
// cache folders tell a home folder carried over to a fresh installation.
// Remote has the same test (settings.cpp).
bool usedBefore()
{
    if (QFileInfo::exists(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/prismosterminalrc"))
        || QFileInfo::exists(QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/prismos-terminal"))) {
        return true;
    }
    QFile accounts(QStringLiteral("/var/lib/prismos-terminal/homebrew-accounts"));
    return accounts.open(QIODevice::ReadOnly) && accounts.readAll().split('\n').contains(QByteArray::number(getuid()));
}

QString shellName(const QString &path)
{
    QString name = QFileInfo(path).fileName();
    if (!name.isEmpty()) {
        name[0] = name[0].toUpper();
    }
    return name.isEmpty() ? QCoreApplication::translate("Config", "Shell") : name;
}

QVariantMap makeProfile(const QString &id, const QString &name)
{
    return QVariantMap{
        {QStringLiteral("id"), id},
        {QStringLiteral("name"), name},
        {QStringLiteral("command"), QString()},
        {QStringLiteral("directory"), QString()},
        {QStringLiteral("icon"), QStringLiteral("terminal")},
    };
}
}

Config *Config::instance()
{
    static Config *config = new Config;
    return config;
}

Config *Config::create(QQmlEngine *, QJSEngine *)
{
    Config *config = instance();
    QJSEngine::setObjectOwnership(config, QJSEngine::CppOwnership);
    return config;
}

Config::Config(QObject *parent)
    : QObject(parent)
    , m_config(KSharedConfig::openConfig(QStringLiteral("prismosterminalrc")))
{
    keepOldDefault();
    read();
    readProfiles();
    readAccent();
    m_watcher = KConfigWatcher::create(m_config);
    connect(m_watcher.data(), &KConfigWatcher::configChanged, this, [this] {
        read();
        readProfiles();
    });
    m_globals = KConfigWatcher::create(KSharedConfig::openConfig(QStringLiteral("kdeglobals")));
    connect(m_globals.data(), &KConfigWatcher::configChanged, this, &Config::readAccent);
}

// Once per account. Reset to defaults leaves the mark, so it gives the new
// default to everyone.
void Config::keepOldDefault()
{
    KConfigGroup g(m_config, general);
    if (g.hasKey("DefaultSchemeSettled")) {
        return;
    }
    if (!g.hasKey("ColourScheme") && usedBefore()) {
        g.writeEntry("ColourScheme", QStringLiteral("Homebrew"));
    }
    g.writeEntry("DefaultSchemeSettled", true);
    m_config->sync();
}

void Config::read()
{
    m_config->reparseConfiguration();
    const KConfigGroup g(m_config, general);
    m_scheme = g.readEntry("ColourScheme", QStringLiteral("PrismOS"));
    m_textColour = g.readEntry("TextColour", QString());
    m_backgroundColour = g.readEntry("BackgroundColour", QString());
    m_promptColour = g.readEntry("PromptColour", QString());
    updateScheme();
    m_fontFamily = g.readEntry("FontFamily", defaultFont());
    m_fontSize = std::clamp(g.readEntry("FontSize", 11), 6, 40);
    m_cursorShape = g.readEntry("CursorShape", QStringLiteral("bar"));
    m_cursorBlink = g.readEntry("CursorBlink", true);
    m_opacity = std::clamp(g.readEntry("Opacity", 100), 30, 100);
    m_blur = g.readEntry("Blur", true);
    m_boldBright = g.readEntry("BoldBright", true);
    m_defaultProfile = g.readEntry("DefaultProfile", QString());
    m_launchColumns = std::clamp(g.readEntry("LaunchColumns", 120), 20, 400);
    m_launchRows = std::clamp(g.readEntry("LaunchRows", 30), 5, 200);
    m_launchMaximised = g.readEntry("LaunchMaximised", false);
    // Selecting copies unless switched off: the quickest
    // way to get a long link or an error out of the terminal.
    m_copyOnSelect = g.readEntry("CopyOnSelect", true);
    m_pasteOnRightClick = g.readEntry("PasteOnRightClick", false);
    m_ctrlCopyPaste = g.readEntry("CtrlCopyPaste", true);
    m_warnMultilinePaste = g.readEntry("WarnMultilinePaste", true);
    m_confirmCloseTabs = g.readEntry("ConfirmCloseTabs", true);
    m_scrollback = g.readEntry("Scrollback", 10000);
    Q_EMIT changed();
}

void Config::write(const char *key, const QVariant &value)
{
    KConfigGroup g(m_config, general);
    g.writeEntry(key, value, KConfig::Notify);
    m_config->sync();
    Q_EMIT changed();
}

#define PRISMOS_SETTER(type, member, setter, key) \
    void Config::setter(type v)                  \
    {                                            \
        if (member == v) {                       \
            return;                              \
        }                                        \
        member = v;                              \
        write(key, QVariant::fromValue(member)); \
    }

PRISMOS_SETTER(const QString &, m_fontFamily, setFontFamily, "FontFamily")
PRISMOS_SETTER(const QString &, m_cursorShape, setCursorShape, "CursorShape")
PRISMOS_SETTER(bool, m_cursorBlink, setCursorBlink, "CursorBlink")
PRISMOS_SETTER(bool, m_blur, setBlur, "Blur")
PRISMOS_SETTER(bool, m_boldBright, setBoldBright, "BoldBright")
PRISMOS_SETTER(const QString &, m_defaultProfile, setDefaultProfile, "DefaultProfile")
PRISMOS_SETTER(bool, m_launchMaximised, setLaunchMaximised, "LaunchMaximised")
PRISMOS_SETTER(bool, m_copyOnSelect, setCopyOnSelect, "CopyOnSelect")
PRISMOS_SETTER(bool, m_pasteOnRightClick, setPasteOnRightClick, "PasteOnRightClick")
PRISMOS_SETTER(bool, m_ctrlCopyPaste, setCtrlCopyPaste, "CtrlCopyPaste")
PRISMOS_SETTER(bool, m_warnMultilinePaste, setWarnMultilinePaste, "WarnMultilinePaste")
PRISMOS_SETTER(bool, m_confirmCloseTabs, setConfirmCloseTabs, "ConfirmCloseTabs")
PRISMOS_SETTER(int, m_scrollback, setScrollback, "Scrollback")
#undef PRISMOS_SETTER

void Config::updateScheme()
{
    m_current = Schemes::customised(Schemes::find(m_scheme), QColor(m_textColour), QColor(m_backgroundColour), QColor(m_promptColour));
}

void Config::writeScheme()
{
    updateScheme();
    const bool custom = m_current.path != Schemes::find(m_scheme).path;
    KConfigGroup g(m_config, general);
    g.writeEntry("ColourScheme", m_scheme, KConfig::Notify);
    auto entry = [&g](const char *key, const QString &value) {
        if (value.isEmpty()) {
            g.deleteEntry(key, KConfig::Notify);
        } else {
            g.writeEntry(key, value, KConfig::Notify);
        }
    };
    entry("TextColour", m_textColour);
    entry("BackgroundColour", m_backgroundColour);
    entry("PromptColour", m_promptColour);
    // For Remote, whose sessions are drawn in the same colours.
    entry("ColourSchemeFile", custom ? m_current.path : QString());
    m_config->sync();
    Schemes::removeCustomised(m_current.path);
    Q_EMIT changed();
}

void Config::setScheme(const QString &v)
{
    if (v != m_scheme) {
        m_scheme = v;
        m_textColour.clear();
        m_backgroundColour.clear();
        m_promptColour.clear();
        writeScheme();
    }
}

void Config::setTextColour(const QString &v)
{
    if (v != m_textColour) {
        m_textColour = v;
        writeScheme();
    }
}

void Config::setBackgroundColour(const QString &v)
{
    if (v != m_backgroundColour) {
        m_backgroundColour = v;
        writeScheme();
    }
}

void Config::setPromptColour(const QString &v)
{
    if (v != m_promptColour) {
        m_promptColour = v;
        writeScheme();
    }
}

void Config::resetAppearance()
{
    KConfigGroup g(m_config, general);
    for (const char *key : {"ColourScheme", "TextColour", "BackgroundColour", "PromptColour", "ColourSchemeFile", "FontFamily", "FontSize",
                            "BoldBright", "CursorShape", "CursorBlink", "Opacity", "Blur"}) {
        g.deleteEntry(key, KConfig::Notify);
    }
    m_config->sync();
    read();
    Schemes::removeCustomised(m_current.path);
}

void Config::setFontSize(int v)
{
    v = std::clamp(v, 6, 40);
    if (v != m_fontSize) {
        m_fontSize = v;
        write("FontSize", v);
    }
}

void Config::setOpacity(int v)
{
    v = std::clamp(v, 30, 100);
    if (v != m_opacity) {
        m_opacity = v;
        write("Opacity", v);
    }
}

void Config::setLaunchColumns(int v)
{
    v = std::clamp(v, 20, 400);
    if (v != m_launchColumns) {
        m_launchColumns = v;
        write("LaunchColumns", v);
    }
}

void Config::setLaunchRows(int v)
{
    v = std::clamp(v, 5, 200);
    if (v != m_launchRows) {
        m_launchRows = v;
        write("LaunchRows", v);
    }
}

QString Config::defaultProfile() const
{
    for (const QVariant &p : m_profiles) {
        if (p.toMap().value(QStringLiteral("id")).toString() == m_defaultProfile) {
            return m_defaultProfile;
        }
    }
    return m_profiles.isEmpty() ? QString() : m_profiles.first().toMap().value(QStringLiteral("id")).toString();
}

QVariantList Config::schemes() const
{
    return Schemes::toVariant();
}

QStringList Config::monospaceFonts() const
{
    QStringList fonts;
    for (const QString &family : QFontDatabase::families()) {
        // Symbol and private families have no Latin letters; they do not
        // belong in a terminal.
        if (family.startsWith(QLatin1Char('.')) || !QFontDatabase::isFixedPitch(family)) {
            continue;
        }
        if (!QFontDatabase::writingSystems(family).contains(QFontDatabase::Latin)) {
            continue;
        }
        fonts.append(family);
    }
    if (!fonts.contains(m_fontFamily)) {
        fonts.append(m_fontFamily);
    }
    fonts.sort(Qt::CaseInsensitive);
    return fonts;
}

QString Config::homePath() const
{
    return QDir::homePath();
}

QString Config::defaultShell() const
{
    const QString shell = qEnvironmentVariable("SHELL");
    return shell.isEmpty() ? QStringLiteral("/bin/bash") : shell;
}

QFont Config::terminalFont() const
{
    QFont font(m_fontFamily);
    font.setPointSize(m_fontSize);
    font.setStyleHint(QFont::TypeWriter);
    font.setFixedPitch(true);
    font.setKerning(false);
    return font;
}

void Config::readProfiles()
{
    QVariantList list;
    const KConfigGroup g(m_config, general);
    const QStringList ids = g.readEntry("Profiles", QStringList());
    for (const QString &id : ids) {
        const KConfigGroup p(m_config, profilePrefix + id);
        QVariantMap profile = makeProfile(id, p.readEntry("Name", shellName(defaultShell())));
        profile.insert(QStringLiteral("command"), p.readEntry("Command", QString()));
        profile.insert(QStringLiteral("directory"), p.readEntry("Directory", QString()));
        profile.insert(QStringLiteral("icon"), p.readEntry("Icon", QStringLiteral("terminal")));
        list.append(profile);
    }
    // The first run has one profile for the login shell. It is only saved
    // with the first change, so until then it follows the login shell.
    if (list.isEmpty()) {
        list.append(makeProfile(QStringLiteral("shell"), shellName(defaultShell())));
    }
    if (list != m_profiles) {
        m_profiles = list;
        Q_EMIT profilesChanged();
        Q_EMIT changed();
    }
}

void Config::writeProfiles()
{
    QStringList ids;
    for (const QString &group : m_config->groupList()) {
        if (group.startsWith(profilePrefix)) {
            m_config->deleteGroup(group, KConfig::Notify);
        }
    }
    for (const QVariant &v : std::as_const(m_profiles)) {
        const QVariantMap p = v.toMap();
        const QString id = p.value(QStringLiteral("id")).toString();
        ids.append(id);
        KConfigGroup g(m_config, profilePrefix + id);
        g.writeEntry("Name", p.value(QStringLiteral("name")).toString(), KConfig::Notify);
        g.writeEntry("Command", p.value(QStringLiteral("command")).toString(), KConfig::Notify);
        g.writeEntry("Directory", p.value(QStringLiteral("directory")).toString(), KConfig::Notify);
        g.writeEntry("Icon", p.value(QStringLiteral("icon")).toString(), KConfig::Notify);
    }
    KConfigGroup(m_config, general).writeEntry("Profiles", ids, KConfig::Notify);
    m_config->sync();
    Q_EMIT profilesChanged();
    Q_EMIT changed();
}

QVariantMap Config::profile(const QString &id) const
{
    for (const QVariant &v : m_profiles) {
        if (v.toMap().value(QStringLiteral("id")).toString() == id) {
            return v.toMap();
        }
    }
    const QString fallback = defaultProfile();
    for (const QVariant &v : m_profiles) {
        if (v.toMap().value(QStringLiteral("id")).toString() == fallback) {
            return v.toMap();
        }
    }
    return {};
}

QString Config::newId() const
{
    for (;;) {
        const QString id = QString::number(QRandomGenerator::global()->bounded(0x10000000u, 0xffffffffu), 16);
        if (profile(id).value(QStringLiteral("id")).toString() != id) {
            return id;
        }
    }
}

QString Config::addProfile()
{
    const QString id = newId();
    m_profiles.append(makeProfile(id, tr("New profile")));
    writeProfiles();
    return id;
}

QString Config::duplicateProfile(const QString &id)
{
    QVariantMap p = profile(id);
    if (p.isEmpty()) {
        return {};
    }
    const QString copyId = newId();
    p.insert(QStringLiteral("id"), copyId);
    p.insert(QStringLiteral("name"), p.value(QStringLiteral("name")).toString() + QStringLiteral(" copy"));
    m_profiles.append(p);
    writeProfiles();
    return copyId;
}

void Config::removeProfile(const QString &id)
{
    if (m_profiles.size() <= 1) {
        return;
    }
    for (int i = 0; i < m_profiles.size(); ++i) {
        if (m_profiles[i].toMap().value(QStringLiteral("id")).toString() == id) {
            m_profiles.removeAt(i);
            writeProfiles();
            return;
        }
    }
}

void Config::setProfileValue(const QString &id, const QString &key, const QString &value)
{
    for (QVariant &v : m_profiles) {
        QVariantMap p = v.toMap();
        if (p.value(QStringLiteral("id")).toString() == id) {
            if (p.value(key).toString() == value) {
                return;
            }
            p.insert(key, value);
            v = p;
            writeProfiles();
            return;
        }
    }
}

void Config::moveProfile(const QString &id, int step)
{
    for (int i = 0; i < m_profiles.size(); ++i) {
        if (m_profiles[i].toMap().value(QStringLiteral("id")).toString() == id) {
            const int to = std::clamp(i + step, 0, int(m_profiles.size()) - 1);
            if (to != i) {
                m_profiles.move(i, to);
                writeProfiles();
            }
            return;
        }
    }
}

void Config::readAccent()
{
    KSharedConfigPtr globals = KSharedConfig::openConfig(QStringLiteral("kdeglobals"));
    globals->reparseConfiguration();
    const QString value = globals->group(QStringLiteral("General")).readEntry("AccentColor");
    QColor colour;
    const QStringList parts = value.split(QLatin1Char(','));
    if (parts.size() >= 3) {
        colour = QColor(parts[0].trimmed().toInt(), parts[1].trimmed().toInt(), parts[2].trimmed().toInt());
    } else if (!value.isEmpty()) {
        colour = QColor(value);
    }
    if (!colour.isValid()) {
        colour = QColor(QStringLiteral("#8fb4ff"));
    }
    if (colour != m_accent) {
        m_accent = colour;
        Q_EMIT accentChanged();
    }
}
