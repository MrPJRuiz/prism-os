#include "setup.h"

#include <KConfigGroup>
#include <KSharedConfig>
#include <KUser>

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QTimer>
#include <QDateTime>
#include <QSettings>
#include <QUrl>

namespace
{
const QString defaultWallpaper = QStringLiteral("/usr/share/wallpapers/PrismOS");
const QString flagFile = QStringLiteral("prismos-welcomerc");

QString localPath(const QString &urlOrPath)
{
    QString path = urlOrPath.startsWith(QLatin1String("file:")) ? QUrl(urlOrPath).toLocalFile() : urlOrPath;
    while (path.length() > 1 && path.endsWith(QLatin1Char('/'))) {
        path.chop(1);
    }
    return path;
}

// A wallpaper package holds the same photo at many sizes; the sheet covers
// the whole screen, so it wants the largest.
QString largestImage(const QString &package)
{
    QDir images(package + QStringLiteral("/contents/images"));
    QString best;
    qint64 bestPixels = 0;
    const auto entries = images.entryList(QDir::Files);
    for (const QString &name : entries) {
        const auto match = QRegularExpression(QStringLiteral("^(\\d+)x(\\d+)")).match(name);
        const qint64 pixels = match.hasMatch() ? match.captured(1).toLongLong() * match.captured(2).toLongLong() : 1;
        if (pixels > bestPixels) {
            bestPixels = pixels;
            best = images.filePath(name);
        }
    }
    return best;
}

QString readFile(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    return QString::fromUtf8(file.readAll());
}

bool processRunning(const QString &name)
{
    const auto pids = QDir(QStringLiteral("/proc")).entryList(QDir::Dirs | QDir::NoDotAndDotDot);
    for (const QString &pid : pids) {
        if (pid.at(0).isDigit() && readFile(QStringLiteral("/proc/%1/comm").arg(pid)).trimmed() == name) {
            return true;
        }
    }
    return false;
}

// Finds the spacer that sits just before Start on the bar. The layout
// script puts an expanding spacer either side of Start and the apps, which
// is what centres them; making the left one collapse puts them on the left
// like Windows 10. The bar is the panel with Start on it: the top bar is a
// panel too, and can come first.
const QString findSpacer = QStringLiteral(
    "var bar = null;"
    "panels().forEach(function (p) { if (!bar && p.widgets('org.prismos.start').length > 0) bar = p; });"
    "var spacer = null;"
    "var foundStart = false;"
    "if (bar) {"
    "  var ws = bar.widgets();"
    "  var byId = {};"
    "  for (var i = 0; i < ws.length; i++) byId[ws[i].id] = ws[i];"
    "  bar.currentConfigGroup = ['General'];"
    "  var order = String(bar.readConfig('AppletOrder', '')).split(';');"
    "  var ordered = [];"
    "  for (var j = 0; j < order.length; j++) if (byId[order[j]]) ordered.push(byId[order[j]]);"
    "  if (ordered.length !== ws.length) ordered = ws;"
    "  var candidate = null;"
    "  for (var k = 0; k < ordered.length; k++) {"
    "    if (ordered[k].type === 'org.prismos.start') { spacer = candidate; foundStart = true; break; }"
    "    if (ordered[k].type === 'org.kde.plasma.panelspacer') candidate = ordered[k];"
    "  }"
    "}");
}

static bool s_planning = false;

void Setup::setPlanning(bool planning)
{
    s_planning = planning;
}

bool Setup::planning()
{
    return s_planning;
}

Setup::Setup(QObject *parent)
    : QObject(parent)
    , m_timeOfDay(s_planning)
{
    readAccent();
    readColourScheme();
    readWallpaper();
    readTaskbarLayout();
}

QString Setup::firstName() const
{
    const KUser user;
    const QString full = user.property(KUser::FullName).toString().section(QLatin1Char(','), 0, 0).trimmed();
    const QString first = full.section(QLatin1Char(' '), 0, 0);
    return first.isEmpty() ? user.loginName() : first;
}

QString Setup::wallpaper() const
{
    if (!m_wallpaper.startsWith(QStringLiteral("file:///usr/share/wallpapers/PrismOS/")))
        return m_wallpaper;
    bool light = m_colourScheme.contains(QLatin1String("Light"));
    if (m_automaticTheme) {
        const auto now = QDateTime::currentDateTime();
        light = now.time().hour() >= 7 && now.time().hour() < 19;
        QSettings sun(QStringLiteral("/run/prism-idle/sun.ini"), QSettings::IniFormat);
        if (sun.value(QStringLiteral("expires")).toLongLong() > now.toMSecsSinceEpoch()) {
            const auto events = sun.value(QStringLiteral("events")).toString().split(QLatin1Char(' '));
            if (m_timeOfDay) {
                for (auto it = events.crbegin(); it != events.crend(); ++it) {
                    const auto scene = it->section(QLatin1Char(':'), 1, 1);
                    if (it->section(QLatin1Char(':'), 0, 0).toLongLong() <= now.toMSecsSinceEpoch()
                        && (scene == QLatin1String("day") || scene == QLatin1String("night") || scene == QLatin1String("sunset") || scene == QLatin1String("dawn")))
                        return QStringLiteral("file:///usr/share/wallpapers/PrismIdle/%1-4K.png").arg(scene);
                }
            }
            for (const auto &event : events) {
                if (event.section(QLatin1Char(':'), 0, 0).toLongLong() <= now.toMSecsSinceEpoch())
                    light = event.endsWith(QLatin1String(":day")) || event.endsWith(QLatin1String(":dawn"));
            }
        }
    }
    return light ? QStringLiteral("file:///usr/share/wallpapers/PrismIdle/day-4K.png")
                 : QStringLiteral("file:///usr/share/wallpapers/PrismIdle/night-4K.png");
}

void Setup::readWallpaper()
{
    KSharedConfigPtr config = KSharedConfig::openConfig(QStringLiteral("plasma-org.kde.plasma.desktop-appletsrc"));
    KConfigGroup containments(config, QStringLiteral("Containments"));
    QString found;
    const auto ids = containments.groupList();
    for (const QString &id : ids) {
        const QString image = containments.group(id)
                                  .group(QStringLiteral("Wallpaper"))
                                  .group(QStringLiteral("org.kde.image"))
                                  .group(QStringLiteral("General"))
                                  .readEntry("Image");
        if (!image.isEmpty()) {
            found = localPath(image);
            break;
        }
    }
    if (found.isEmpty()) {
        found = defaultWallpaper;
    }
    if (QFileInfo(found).isDir()) {
        found = largestImage(found);
    }
    m_wallpaper = found.isEmpty() ? QString() : QUrl::fromLocalFile(found).toString();
}

void Setup::readAccent()
{
    KSharedConfigPtr config = KSharedConfig::openConfig(QStringLiteral("kdeglobals"));
    config->reparseConfiguration();
    const QString value = config->group(QStringLiteral("General")).readEntry("AccentColor");
    QColor colour;
    const QStringList parts = value.split(QLatin1Char(','));
    if (parts.size() >= 3) {
        colour = QColor(parts[0].trimmed().toInt(), parts[1].trimmed().toInt(), parts[2].trimmed().toInt());
    } else if (!value.isEmpty()) {
        colour = QColor(value);
    }
    m_accent = colour.isValid() ? colour : QColor(QStringLiteral("#8fb4ff"));
}

void Setup::setAccent(const QColor &colour)
{
    // The same two steps as Settings > Personalisation > Colours: the tool
    // recolours selections and title bars and tells running apps, then the
    // key Prism OS widgets read is written after it so the tool's own write
    // of kdeglobals cannot undo it.
    const auto writeKey = [colour] {
        KSharedConfigPtr config = KSharedConfig::openConfig(QStringLiteral("kdeglobals"));
        config->reparseConfiguration();
        KConfigGroup general = config->group(QStringLiteral("General"));
        const QString rgb = QStringLiteral("%1,%2,%3").arg(colour.red()).arg(colour.green()).arg(colour.blue());
        general.writeEntry("AccentColor", rgb, KConfig::Notify);
        general.writeEntry("LastUsedCustomAccentColor", rgb, KConfig::Notify);
        config->sync();
    };

    if (hasProgram(QStringLiteral("plasma-apply-colorscheme"))) {
        auto process = new QProcess(this);
        connect(process, &QProcess::finished, this, [process, writeKey] {
            process->deleteLater();
            writeKey();
        });
        process->start(QStringLiteral("plasma-apply-colorscheme"), {QStringLiteral("--accent-color"), colour.name(QColor::HexRgb)});
    } else {
        writeKey();
    }
    m_accent = colour;
    Q_EMIT accentChanged();
}

void Setup::readColourScheme()
{
    KSharedConfigPtr config = KSharedConfig::openConfig(QStringLiteral("kdeglobals"));
    config->reparseConfiguration();
    m_colourScheme = config->group(QStringLiteral("General")).readEntry("ColorScheme", QStringLiteral("PrismOS"));
    if (!s_planning) {
        KSharedConfigPtr prismos = KSharedConfig::openConfig(QStringLiteral("prismosrc"));
        prismos->reparseConfiguration();
        const auto mode = prismos->group(QStringLiteral("Theme")).readEntry("Mode", QStringLiteral("automatic"));
        m_timeOfDay = mode == QLatin1String("time-of-day");
        m_automaticTheme = m_timeOfDay || mode == QLatin1String("automatic");
    }
}

// The key Settings writes and prismos-auto-theme watches: while it says
// "automatic", that helper switches the theme at sunrise and sunset.
void Setup::writeThemeMode(const QString &mode)
{
    KSharedConfigPtr prismos = KSharedConfig::openConfig(QStringLiteral("prismosrc"));
    prismos->group(QStringLiteral("Theme")).writeEntry("Mode", mode, KConfig::Notify);
    prismos->sync();
}

// While planning, the choice only goes into the plan: the helper runs in the
// new account's own session, where apply() writes the key.
void Setup::setTimeOfDay()
{
    m_timeOfDay = m_automaticTheme = true;
    if (!s_planning) writeThemeMode(QStringLiteral("time-of-day"));
    Q_EMIT colourSchemeChanged();
}

void Setup::setAutomaticTheme()
{
    m_timeOfDay = false;
    if (!hasColourScheme(QStringLiteral("PrismOSLight"))) {
        return;
    }
    m_automaticTheme = true;
    if (!s_planning) {
        writeThemeMode(QStringLiteral("automatic"));
    }
    Q_EMIT colourSchemeChanged();
}

bool Setup::hasColourScheme(const QString &name) const
{
    return !name.isEmpty()
        && !QStandardPaths::locate(QStandardPaths::GenericDataLocation, QStringLiteral("color-schemes/%1.colors").arg(name)).isEmpty();
}

// As Settings > Personalisation does it: the tool switches every app and
// writes ColorScheme, which PrismOS.UI watches; applying a scheme resets the
// accent key, so the accent is put back once the tool is done.
void Setup::setColourScheme(const QString &name)
{
    if (!hasColourScheme(name)) {
        return;
    }
    if (m_automaticTheme || !s_planning) {
        m_timeOfDay = m_automaticTheme = false;
        if (!s_planning) {
            writeThemeMode(name == QLatin1String("PrismOSLight") ? QStringLiteral("light") : QStringLiteral("dark"));
        }
        Q_EMIT colourSchemeChanged();
    }
    if (name == m_colourScheme) {
        return;
    }
    const QColor accent = m_accent;
    if (hasProgram(QStringLiteral("plasma-apply-colorscheme"))) {
        auto process = new QProcess(this);
        connect(process, &QProcess::finished, this, [this, process, accent] {
            process->deleteLater();
            setAccent(accent);
        });
        process->start(QStringLiteral("plasma-apply-colorscheme"), {name});
    } else {
        KSharedConfigPtr config = KSharedConfig::openConfig(QStringLiteral("kdeglobals"));
        config->group(QStringLiteral("General")).writeEntry("ColorScheme", name, KConfig::Notify);
        config->sync();
    }
    m_colourScheme = name;
    Q_EMIT colourSchemeChanged();
}

QString Setup::evaluatePlasmaScript(const QString &script, bool *ok)
{
    auto message = QDBusMessage::createMethodCall(QStringLiteral("org.kde.plasmashell"), QStringLiteral("/PlasmaShell"),
                                                  QStringLiteral("org.kde.PlasmaShell"), QStringLiteral("evaluateScript"));
    message << script;
    const QDBusMessage reply = QDBusConnection::sessionBus().call(message, QDBus::Block, 3000);
    const bool good = reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty();
    if (ok) {
        *ok = good;
    }
    return good ? reply.arguments().constFirst().toString().trimmed() : QString();
}

void Setup::readTaskbarLayout()
{
    if (s_planning) {
        // Every new account starts with the bar centred.
        m_taskbarLayoutKnown = true;
        m_taskbarLayout = Centred;
        return;
    }
    bool ok = false;
    const QString answer = evaluatePlasmaScript(findSpacer
                                                    + QStringLiteral("if (spacer) { spacer.currentConfigGroup = ['General'];"
                                                                     " print(String(spacer.readConfig('expanding', true))); }"
                                                                     " else if (foundStart) { print('left'); }"),
                                                &ok);
    // Without the spacer the bar is already on the left and there is nothing
    // that would centre it again, so the choice is only offered with one.
    m_taskbarLayoutKnown = ok && (answer == QLatin1String("true") || answer == QLatin1String("false"));
    m_taskbarLayout = (answer == QLatin1String("false") || answer == QLatin1String("left")) ? LeftAligned : Centred;
    Q_EMIT taskbarLayoutChanged();
}

void Setup::setTaskbarLayout(int layout)
{
    const bool left = layout == LeftAligned;
    if (s_planning) {
        m_taskbarLayout = left ? LeftAligned : Centred;
        Q_EMIT taskbarLayoutChanged();
        return;
    }
    bool ok = false;
    const QString answer = evaluatePlasmaScript(findSpacer
                                                    + QStringLiteral("if (spacer) { spacer.currentConfigGroup = ['General'];"
                                                                     " spacer.writeConfig('expanding', %1);"
                                                                     " spacer.writeConfig('length', %2);"
                                                                     " spacer.reloadConfig(); print('ok'); }")
                                                          .arg(left ? QStringLiteral("false") : QStringLiteral("true"), left ? QStringLiteral("0") : QStringLiteral("32")),
                                                &ok);
    // The card only moves when the bar did; otherwise the choice is shown
    // as unavailable rather than pretending it worked.
    if (ok && answer == QLatin1String("ok")) {
        m_taskbarLayout = left ? LeftAligned : Centred;
    } else {
        m_taskbarLayoutKnown = false;
    }
    Q_EMIT taskbarLayoutChanged();
}

void Setup::finish()
{
    KSharedConfigPtr config = KSharedConfig::openConfig(flagFile);
    KConfigGroup general = config->group(QStringLiteral("General"));
    general.writeEntry("Done", true);
    // Read by the autostart entry's start condition, so the session does not
    // even start this program again.
    general.writeEntry("ShowWelcome", false);
    config->sync();
}

void Setup::quit()
{
    QCoreApplication::quit();
}

bool Setup::alreadyDone()
{
    KSharedConfigPtr config = KSharedConfig::openConfig(flagFile);
    return config->group(QStringLiteral("General")).readEntry("Done", false);
}

QString Setup::reasonNotToRun()
{
    // prismos-live creates this account for the live ISO; nobody keeps
    // anything there, so there is nothing to set up.
    if (KUser().loginName() == QLatin1String("live")) {
        return QStringLiteral("live user");
    }
    const QString cmdline = readFile(QStringLiteral("/proc/cmdline"));
    if (cmdline.contains(QLatin1String("rd.live.image")) || cmdline.contains(QLatin1String("boot=live"))
        || QFileInfo::exists(QStringLiteral("/run/initramfs/live"))) {
        return QStringLiteral("live session");
    }
    if (processRunning(QStringLiteral("calamares"))) {
        return QStringLiteral("installer running");
    }
    return {};
}

bool Setup::hasProgram(const QString &program)
{
    return !QStandardPaths::findExecutable(program).isEmpty();
}

QVariantMap Setup::plan() const
{
    return {
        {QStringLiteral("accent"), m_accent.name(QColor::HexRgb)},
        {QStringLiteral("colourScheme"), m_colourScheme},
        {QStringLiteral("automaticTheme"), m_automaticTheme},
        {QStringLiteral("timeOfDay"), m_timeOfDay},
        {QStringLiteral("taskbarLeft"), m_taskbarLayout == LeftAligned},
    };
}

void Setup::apply(const QVariantMap &plan, std::function<void()> done)
{
    const QColor accent(plan.value(QStringLiteral("accent")).toString());
    const QString scheme = plan.value(QStringLiteral("colourScheme")).toString();
    if (hasColourScheme(scheme) && (scheme != m_colourScheme || !plan.value(QStringLiteral("automaticTheme"), true).toBool())) {
        // Applying a scheme puts the accent back once it is done.
        if (accent.isValid()) {
            m_accent = accent;
        }
        setColourScheme(scheme);
    } else if (accent.isValid() && accent != m_accent) {
        setAccent(accent);
    }
    if (plan.value(QStringLiteral("timeOfDay")).toBool()) {
        setTimeOfDay();
    } else if (plan.value(QStringLiteral("automaticTheme"), true).toBool()) {
        setAutomaticTheme();
    }

    if (!plan.value(QStringLiteral("taskbarLeft")).toBool()) {
        done();
        return;
    }
    // The taskbar belongs to plasmashell, which may still be starting when
    // the welcome does at sign-in. It is asked again for up to a minute.
    auto *tries = new int(0);
    auto *timer = new QTimer(this);
    connect(timer, &QTimer::timeout, this, [this, timer, tries, done] {
        readTaskbarLayout();
        if (m_taskbarLayoutKnown || ++*tries >= 30) {
            timer->stop();
            timer->deleteLater();
            delete tries;
            if (m_taskbarLayoutKnown) {
                setTaskbarLayout(LeftAligned);
            }
            done();
        }
    });
    timer->start(2000);
}
