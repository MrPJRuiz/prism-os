.pragma library
.import QtCore 6.5 as Core

// notifyrc identifiers are stable across languages. Never infer a destination
// from the title or body, or run a command supplied by a notification.
function fallback(service, desktopEntry) {
    const entry = String(desktopEntry || "").replace(/\.desktop$/, "");
    switch (service) {
    case "networkmanagement": return { page: "network" };
    case "bluedevil": return { page: "bluetooth" };
    case "powerdevil": return { page: "power" };
    case "freespacenotifier": return { page: "storage" };
    case "org.kde.kded.smart": return { page: "hardwarecenter" };
    case "devicenotifications": return { page: "devices" };
    case "printmanager": return { page: "printers" };
    case "kded_bolt": return { page: "thunderbolt" };
    case "kaccess": return { page: "accessibility" };
    case "phonon": return { page: "sound" };
    case "oom-notifier":
    case "oom_notifier": return application("org.prismos.taskmanager");
    }
    if (entry === "org.kde.org_kde_powerdevil")
        return { page: "power" };
    return application(entry);
}

function application(entry) {
    // These desktop files identify services, not launchable windows.
    if (!entry || /[/\\\x00-\x1f]/.test(entry) || entry.startsWith(".")
            || /^(org\.kde\.(kded[56]|plasmashell|kwin|ksmserver)|org\.freedesktop\.impl\.portal\.desktop\.kde|xdg-desktop-portal-gtk)$/i.test(entry))
        return null;
    const url = Core.StandardPaths.locate(Core.StandardPaths.ApplicationsLocation, entry + ".desktop").toString();
    if (!url.startsWith("file:///"))
        return null;
    return { entry: entry, path: decodeURIComponent(url.slice(7)) };
}
