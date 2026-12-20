// Local wall clock. Never send a location or query a service from the desktop.
function period(hour) {
    if (hour < 5 || hour >= 21) return "night";
    if (hour < 7) return "sunrise";
    if (hour < 11) return "morning";
    if (hour < 17) return "day";
    if (hour < 19) return "sunset";
    return "dusk";
}

function scene(now, reports) {
    let latest = 0;
    let effect = "clear";
    for (const value of reports) {
        const [stamp, icon, wind] = String(value).split("|");
        const date = Number(stamp);
        if (!(date > latest && date <= now && now - date < 90 * 60000)) continue;
        latest = date;
        if (/snow|sleet|hail|flurr/.test(icon)) effect = "snow";
        else if (/rain|drizzle|shower|storm|thunder/.test(icon)) effect = "rain";
        else if (/wind|breez/.test(icon) || Number(wind) >= 30) effect = "wind";
        else effect = "clear";
    }
    return period(new Date(now).getHours()) + "-" + effect + "-4K.png";
}
