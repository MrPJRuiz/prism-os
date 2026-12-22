#include "parts.h"

#include <QCoreApplication>
#include <QFileInfo>
#include <QVariantMap>

namespace Parts
{
const QList<Part> &all()
{
    static const QList<Part> parts{
        {QStringLiteral("files"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Files")), {QStringLiteral("prismos-files")}, QStringLiteral("prismos-files")},
        {QStringLiteral("settings"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Settings")), {QStringLiteral("prismos-settings")}, QStringLiteral("prismos-settings")},
        {QStringLiteral("store"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Store")), {QStringLiteral("prismos-store"), QStringLiteral("packagekitd"), QStringLiteral("flatpak")},
         QStringLiteral("prismos-store")},
        {QStringLiteral("mail"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Mail")),
         {QStringLiteral("prismos-mail"), QStringLiteral("evolution-source-registry"), QStringLiteral("evolution-addressbook-factory")},
         QStringLiteral("prismos-mail")},
        // Calendar means Mail's Calendar and the calendar that opens from
        // the taskbar's clock, so the taskbar's logs come with it too.
        {QStringLiteral("calendar"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Calendar")),
         {QStringLiteral("prismos-calendar"), QStringLiteral("prismos-mail"), QStringLiteral("evolution-calendar-factory"), QStringLiteral("plasmashell"),
          QStringLiteral("kwin_wayland")},
         QStringLiteral("prismos-mail"),
         {QStringLiteral("prismos-mail"), QStringLiteral("plasmashell"), QStringLiteral("kwin_wayland")}},
        {QStringLiteral("remote"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Remote")), {QStringLiteral("prismos-remote")}, QStringLiteral("prismos-remote")},
        {QStringLiteral("pdf"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "PDF")), {QStringLiteral("prismos-pdf")}, QStringLiteral("prismos-pdf")},
        {QStringLiteral("notes"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Notes")), {QStringLiteral("prismos-notes")}, QStringLiteral("prismos-notes")},
        {QStringLiteral("capture"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Capture")), {QStringLiteral("prismos-capture"), QStringLiteral("prismos-screenshot")},
         QStringLiteral("prismos-capture")},
        {QStringLiteral("music"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Music")), {QStringLiteral("prismos-music")}, QStringLiteral("prismos-music")},
        {QStringLiteral("videos"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Videos")), {QStringLiteral("prismos-videos")}, QStringLiteral("prismos-videos")},
        {QStringLiteral("taskmanager"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Task Manager")), {QStringLiteral("prismos-taskmanager")}, QStringLiteral("prismos-taskmanager")},
        {QStringLiteral("terminal"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Terminal")), {QStringLiteral("prismos-terminal")}, QStringLiteral("prismos-terminal")},
        {QStringLiteral("office"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Write and Tables")), {QStringLiteral("soffice.bin"), QStringLiteral("oosplash")},
         QStringLiteral("prismos-office")},
        {QStringLiteral("windows"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Windows mode")),
         {QStringLiteral("prismos-winmode"), QStringLiteral("prismos-winmode-agent"), QStringLiteral("prismos-rdp"), QStringLiteral("prismos-run"),
          QStringLiteral("prismos-appbridge")},
         QStringLiteral("prismos-winmode")},
        {QStringLiteral("desktop"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Desktop, Start and taskbar")),
         {QStringLiteral("plasmashell"), QStringLiteral("kwin_wayland"), QStringLiteral("ksmserver"), QStringLiteral("startplasma-wayland")},
         QStringLiteral("prismos-shell")},
        {QStringLiteral("signin"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Signing in and the lock screen")),
         {QStringLiteral("sddm"), QStringLiteral("sddm-greeter-qt6"), QStringLiteral("kscreenlocker_greet")}, QStringLiteral("prismos-branding")},
        {QStringLiteral("network"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Wi-Fi and network")),
         {QStringLiteral("NetworkManager"), QStringLiteral("wpa_supplicant"), QStringLiteral("nm-applet")}, {}},
        {QStringLiteral("bluetooth"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Bluetooth")), {QStringLiteral("bluetoothd")}, {}},
        {QStringLiteral("sound"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Sound")),
         {QStringLiteral("pipewire"), QStringLiteral("wireplumber"), QStringLiteral("pipewire-pulse")}, {}},
        {QStringLiteral("updates"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Updates")),
         {QStringLiteral("packagekitd"), QStringLiteral("unattended-upgrade"), QStringLiteral("apt"), QStringLiteral("apt-get"),
          QStringLiteral("prismos-store")},
         {}},
        {QStringLiteral("welcome"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Welcome")), {QStringLiteral("prismos-welcome")}, QStringLiteral("prismos-welcome")},
        {QStringLiteral("system"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Starting up, sleep or shutting down")), {}, {}},
        {QStringLiteral("other"), QStringLiteral(QT_TRANSLATE_NOOP("Parts", "Something else")), {}, {}},
    };
    return parts;
}

const Part &byId(const QString &id)
{
    for (const Part &part : all()) {
        if (part.id == id) {
            return part;
        }
    }
    return all().last();
}

bool known(const QString &id)
{
    for (const Part &part : all()) {
        if (part.id == id) {
            return true;
        }
    }
    return false;
}

const Part &byProgram(const QString &program)
{
    const QString name = QFileInfo(program).fileName();
    for (const Part &part : all()) {
        if (part.programs.contains(name) && !part.borrowed.contains(name)) {
            return part;
        }
    }
    return all().last();
}

QString shownName(const Part &part)
{
    return QCoreApplication::translate("Parts", part.name.toUtf8().constData());
}

QVariantList choices()
{
    QVariantList list;
    for (const Part &part : all()) {
        list.append(QVariantMap{{QStringLiteral("value"), part.id}, {QStringLiteral("text"), shownName(part)}});
    }
    return list;
}
}
