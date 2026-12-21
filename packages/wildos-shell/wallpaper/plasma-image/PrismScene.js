// Public solar schedule shared by the desktop, lock screen and greeter.
// Only return known scene names, even if the schedule is incomplete.
function period(settings, now) {
    if (now === undefined) now = Date.now();
    settings.sync();
    if (now < Number(settings.value("expires", 0))) {
        const events = String(settings.value("events", "")).split(" ");
        for (let i = events.length - 1; i >= 0; --i) {
            const pair = events[i].split(":");
            if (Number(pair[0]) <= now && /^(dawn|day|sunset|night)$/.test(pair[1]))
                return pair[1];
        }
    }
    // Early boot or no zone coordinates. Match the automatic theme.
    const local = new Date(now);
    const minutes = local.getHours() * 60 + local.getMinutes();
    if (minutes < 375 || minutes >= 1185) return "night";
    if (minutes < 465) return "dawn";
    return minutes < 1095 ? "day" : "sunset";
}

function image(name) {
    return "file:///usr/share/wallpapers/PrismIdle/" + name + "-4K.png";
}
