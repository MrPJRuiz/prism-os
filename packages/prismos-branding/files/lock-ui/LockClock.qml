import QtQuick
import QtCore as Core
import PrismOS.UI as UI

// A single header for the session locker and SDDM. Each reads its own settings.
Item {
    id: header
    property var preview: null
    property bool allowClock: true
    property real clockOpacity: 1
    property real shift: 0
    readonly property bool compact: width < 1080
    property bool ready: false
    Component.onCompleted: ready = true
    readonly property int position: ready ? Number(settings.value("Position", 0)) : 0
    readonly property int unit: ready ? Number(settings.value("Unit", 0)) : 0
    property date now: new Date()
    readonly property var locale: Qt.locale(qsTr("en_GB", "locale for day and month names"))
    readonly property string datePattern: Qt.locale(UI.RegionFormat.time).dateFormat(Locale.LongFormat)
        .replace(/[, .]*y+[.年]?/, "").replace(/d{3,4}/, "").replace(/^[ ,.-]+|[ ,.-]+$/g, "")

    function shows(key) {
        return preview ? preview[key] : ready && String(settings.value(key, true)) !== "false";
    }

    Core.Settings {
        id: settings
        location: Core.StandardPaths.writableLocation(Core.StandardPaths.ConfigLocation) + "/prismosrc"
        category: "LockScreen"
    }

    Core.Settings {
        id: locationSettings
        location: settings.location
        category: "Location"
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: header.now = new Date()
    }

    implicitHeight: Math.max(70, face.y + face.height)
    Row {
        visible: header.shows("Logo")
        x: header.compact ? 18 : 42
        y: header.compact ? 18 : 37
        spacing: 11
        Image { width: 37; height: 37; source: "mark.png" }
        UI.Label {
            anchors.verticalCenter: parent.verticalCenter
            text: "Prism OS"
            size: 22
            font.weight: UI.Style.weightBold
            color: "white"
        }
    }

    Row {
        id: face
        anchors.horizontalCenter: parent.horizontalCenter
        y: (header.compact ? 84 : Math.round(header.parent.height * 85 / 900)) + header.shift
        opacity: header.clockOpacity
        spacing: header.compact ? 18 : 32
        scale: Math.min(1, (header.compact ? header.width - 32 : header.width - 650) / Math.max(1, implicitWidth))
        Behavior on opacity { NumberAnimation { duration: UI.Style.motionNormal } }
        Text {
            id: time
            visible: header.allowClock && header.shows("Clock")
            anchors.verticalCenter: parent.verticalCenter
            text: UI.TimeFormat.withoutMarker(header.now).replace(/^([^:]+:[^:]+):.*$/, "$1").replace(":", "<font color='#a7f5ff'>:</font>")
            textFormat: Text.StyledText
            font.family: UI.Style.fontFamily
            font.pixelSize: header.compact ? 80 : 115
            font.letterSpacing: header.compact ? -5.2 : -7.475
            renderType: Text.CurveRendering
            color: "white"
        }
        Rectangle {
            visible: time.visible && day.visible
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: header.compact ? 58 : 80
            color: "#66ffffff"
        }
        Column {
            id: day
            visible: header.allowClock && header.shows("Date")
            anchors.verticalCenter: parent.verticalCenter
            UI.Label {
                text: header.locale.toString(header.now, "dddd")
                size: header.compact ? 19 : 25
                color: "white"
            }
            UI.Label {
                text: header.locale.toString(header.now, header.datePattern)
                size: header.compact ? 19 : 25
                color: "#a7f5ff"
            }
        }
    }

    Loader {
        active: header.ready && header.shows("Weather") && String(locationSettings.value("Enabled", true)) !== "false"
        source: "LocalWeather.qml"
        anchors.right: parent.right
        anchors.rightMargin: header.compact ? 18 : 43
        y: header.compact ? 14 : 35
        onLoaded: {
            item.showCity = Qt.binding(() => header.shows("City"));
            item.unit = Qt.binding(() => header.preview ? header.preview.Unit : header.unit);
            item.limit = Qt.binding(() => Math.min(290, header.width - 215));
        }
    }
}
