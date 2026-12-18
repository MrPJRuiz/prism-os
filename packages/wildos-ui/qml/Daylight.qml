pragma Singleton
import QtQuick
import WildOS.UI

// The stored Image is a usable fallback even outside the sysVoid desktop.
// Share one clock and request across all displays in the same engine.
QtObject {
    id: clock
    readonly property string directory: "/usr/share/wildos/daylight/"
    readonly property string automatic: directory + "auto.jpg"
    readonly property var scenes: [
        { file: "dawn", accent: "#c6afff", title: qsTr("Dawn") },
        { file: "day", accent: "#78bfff", title: qsTr("Day") },
        { file: "sun", accent: "#70d8ff", title: qsTr("Full sun") },
        { file: "sunset", accent: "#ff9985", title: qsTr("Sunset") },
        { file: "night", accent: "#b99bff", title: qsTr("Night") }
    ]
    property int clients: 0
    readonly property string location: Theme.daylightLocation
    property double now: Date.now()
    property var report: null
    property var pending: null
    property double attempted: 0
    readonly property bool usingWeather: report !== null && now >= report.received
        && now - report.received < 3600000
    readonly property int current: sceneAt(now, usingWeather ? report : null)

    function picture(index: int): string {
        return directory + scenes[index].file + ".png";
    }

    function resolve(path: string): string {
        return path === automatic ? picture(current) : path;
    }

    // Curated from the skies, ignoring the shared logo and foreground.
    // A fixed scene uses the same palette as its automatic counterpart.
    function accentFor(path: string): string {
        const resolved = resolve(path);
        for (let i = 0; i < scenes.length; ++i) {
            if (resolved === picture(i)) return scenes[i].accent;
        }
        return "";
    }

    function coordinates(text: string): string {
        const parts = text.split(",");
        if (parts.length !== 2 || !parts.every(s => /^[+-]?(?:[0-9]+[.]?[0-9]*|[.][0-9]+)$/.test(s.trim())))
            return "";
        const lat = Number(parts[0]), lon = Number(parts[1]);
        if (Math.abs(lat) > 90 || Math.abs(lon) > 180)
            return "";
        return lat.toFixed(2) + ", " + lon.toFixed(2);
    }

    function sceneAt(ms, forecast) {
        const d = new Date(ms);
        const hour = 3600000;
        const rise = forecast ? forecast.rise : d.setHours(6, 0, 0, 0);
        const set = forecast ? forecast.set : d.setHours(18, 0, 0, 0);
        const twilight = Math.min(hour, (set - rise) / 4);
        if (ms < rise - twilight || ms >= set + twilight) return 4;
        if (ms < rise + twilight) return 0;
        if (ms >= set - twilight) return 3;
        // The bright scene spans the middle third of a clear day.
        const nearNoon = Math.abs(ms - (rise + set) / 2) < (set - rise) / 6;
        return nearNoon && (!forecast || forecast.clear) ? 2 : 1;
    }

    function parseReport(data, ms) {
        const rise = data.daily.sunrise[0] * 1000;
        const set = data.daily.sunset[0] * 1000;
        const code = data.current.weather_code;
        if (!(rise > 0 && set > rise && set - rise < 86400000)
                || Math.abs(ms - (rise + set) / 2) > 50400000
                || !Number.isInteger(code) || code < 0 || code > 99)
            return null;
        return { rise, set, clear: code <= 1, received: ms };
    }

    function cancel() {
        timeout.stop();
        const request = pending;
        pending = null;
        if (request) request.abort();
    }

    function refresh() {
        now = Date.now();
        if (!clients || !location || pending || Math.abs(now - attempted) < 1800000)
            return;
        const pair = coordinates(location).split(", ");
        if (pair.length !== 2) return;
        attempted = now;
        const request = new XMLHttpRequest();
        pending = request;
        request.onreadystatechange = function() {
            if (pending !== request || request.readyState !== XMLHttpRequest.DONE) return;
            pending = null;
            timeout.stop();
            if (request.status !== 200) return;
            try {
                const parsed = parseReport(JSON.parse(request.responseText), Date.now());
                now = Date.now();
                if (parsed) report = parsed;
            } catch (error) {
                // Keep the last good result only until its expiry.
            }
        };
        request.open("GET", "https://api.open-meteo.com/v1/forecast?latitude=" + pair[0]
            + "&longitude=" + pair[1] + "&timezone=auto&timeformat=unixtime&forecast_days=1"
            + "&daily=sunrise,sunset&current=weather_code");
        timeout.start();
        request.send();
    }

    onLocationChanged: {
        if (pending) cancel();
        report = null;
        attempted = 0;
        if (clients) refresh();
    }
    onClientsChanged: {
        if (clients) refresh();
        else if (pending) cancel();
    }
    readonly property Timer timeout: Timer {
        interval: 15000
        onTriggered: clock.cancel()
    }
    readonly property Timer ticker: Timer {
        interval: 15000
        running: clock.clients > 0
        repeat: true
        onTriggered: clock.refresh()
    }
}
