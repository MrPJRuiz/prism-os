import QtQuick
import QtCore as Core
import PrismOS.UI as UI

Rectangle {
    id: glass
    property bool menuSurface: false
    property string phase: "day"
    Core.Settings {
        id: solar
        location: "file:///run/prism-idle/sun.ini"
    }
    function refresh() {
        solar.sync()
        const now = Date.now()
        const h = new Date(now).getHours()
        let next = h < 5 || h >= 20 ? "night" : h < 8 ? "dawn" : h < 17 ? "day" : "sunset"
        if (Number(solar.value("expires", 0)) > now) {
            for (const item of String(solar.value("events", "")).split(" ")) {
                const pair = item.split(":")
                if (Number(pair[0]) <= now && ["dawn","day","sunset","night"].includes(pair[1]))
                    next = pair[1]
            }
        }
        phase = next
    }
    Timer { running: true; repeat: true; interval: 30000; triggeredOnStart: true; onTriggered: glass.refresh() }
    readonly property color tint: UI.Style.dark
        ? (phase === "sunset" ? "#32243e" : phase === "dawn" ? "#29344f" : "#10243f")
        : (phase === "sunset" ? "#ffeadf" : phase === "dawn" ? "#f0eeff" : phase === "night" ? "#dce6ff" : "#ebf4ff")
    color: Qt.rgba(tint.r, tint.g, tint.b, menuSurface ? 0.64 : 0.83)
    border.width: menuSurface ? 1 : 0
    border.color: UI.Style.dark ? "#40cfe6ff" : "#daffffff"
    Behavior on color { ColorAnimation { duration: UI.Style.reducedMotion ? 0 : 850 } }
}
