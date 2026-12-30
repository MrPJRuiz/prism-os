import QtQuick
import QtCore as Core
import PrismOS.UI as UI

// Reading the same small, atomic snapshot on every display keeps networking
// and provider failures out of both authentication processes.
Row {
    id: weather
    property color ink: "white"
    property bool showCity: true
    property int unit: 2
    property int limit: 270
    property string city
    property real celsius
    property int code
    property bool day
    property bool fresh: false
    readonly property bool fahrenheit: unit === 2 || (unit === 0 && UI.RegionFormat.fahrenheit)
    readonly property string condition: {
        if (code === 0) return qsTr("Clear");
        if (code === 1) return qsTr("Mostly clear");
        if (code === 2) return qsTr("Partly cloudy");
        if (code === 3) return qsTr("Cloudy");
        if (code <= 48) return qsTr("Fog");
        if (code <= 55) return qsTr("Drizzle");
        if ([56, 57, 66, 67].includes(code)) return qsTr("Freezing rain");
        if (code >= 95) return qsTr("Thunderstorms");
        if (code >= 85 || (code >= 71 && code <= 77)) return qsTr("Snow");
        return qsTr("Rain");
    }
    visible: fresh && limit >= 130
    spacing: 14

    Core.Settings {
        id: cache
        location: "file:///run/prism-lock-weather/current.ini"
    }
    function update() {
        cache.sync();
        const age = Date.now() / 1000 - Number(cache.value("observed", 0));
        city = String(cache.value("city", ""));
        celsius = Number(cache.value("celsius", NaN));
        code = Number(cache.value("code", -1));
        day = Number(cache.value("day", 0)) === 1;
        fresh = age >= -300 && age < 2700 && isFinite(celsius) && code >= 0 && code <= 99;
    }
    Component.onCompleted: update()
    Timer {
        running: true
        repeat: true
        interval: 3000
        onTriggered: weather.update()
    }

    Item {
        width: 50
        height: 50
        anchors.verticalCenter: parent.verticalCenter
        UI.Icon {
            visible: weather.code < 3
            anchors.right: parent.right
            name: weather.day ? "sun" : "moon"
            size: weather.code === 0 ? 46 : 31
            color: weather.day ? "#ffe598" : "#a7f5ff"
        }
        UI.Icon {
            visible: weather.code > 0
            anchors.bottom: parent.bottom
            name: "cloud"
            size: 44
            color: weather.ink
        }
        UI.Label {
            visible: weather.code > 3
            anchors.horizontalCenter: parent.horizontalCenter
            y: 35
            text: weather.code >= 95 ? "ϟ" : weather.code >= 85 || (weather.code >= 71 && weather.code <= 77) ? "✳" : weather.code <= 48 ? "≋" : "╱ ╱"
            color: weather.ink
        }
    }
    UI.Label {
        id: degrees
        anchors.verticalCenter: parent.verticalCenter
        text: weather.fahrenheit ? Math.round(weather.celsius * 1.8 + 32) + "°F" : Math.round(weather.celsius) + "°C"
        size: 34
        font.weight: UI.Style.weightMedium
        color: weather.ink
    }
    Rectangle {
        visible: details.visible
        anchors.verticalCenter: parent.verticalCenter
        height: 44
        width: 1
        color: "#66ffffff"
    }
    Column {
        id: details
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, weather.limit - degrees.width - 93)
        visible: width >= 65
        UI.Label {
            visible: weather.showCity && text.length > 0
            text: weather.city
            textFormat: Text.PlainText
            width: parent.width
            size: 19
            color: weather.ink
        }
        UI.Label {
            text: weather.condition
            width: parent.width
            size: 17
            color: weather.ink
        }
    }
}
