import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.prismos.shell as PrismOS
import PrismOS.UI as UI
import "file:///usr/share/prismos/lock-ui" as Still

PlasmoidItem {
    id: sky
    readonly property real s: PrismOS.TaskbarStyle.scale
    readonly property bool small: Screen.width < 1150 || PrismOS.TaskbarStyle.vertical
    readonly property string temp: Math.round(current.fahrenheit ? current.celsius * 1.8 + 32 : current.celsius) + (current.fahrenheit ? "°F" : "°C")
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.status: current.fresh ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.HiddenStatus
    Layout.minimumWidth: Math.round((small ? 46 : 166) * s)
    Layout.maximumWidth: Layout.minimumWidth
    toolTipMainText: current.city
    toolTipSubText: temp + "  " + current.condition
    Still.LocalWeather { id: current; opacity: 0; limit: 0 }
    preferredRepresentation: fullRepresentation
    fullRepresentation: Item {
        Row {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: 10 * sky.s
            spacing: 9 * sky.s
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: 32 * sky.s
                height: width
                UI.Icon {
                    anchors.right: parent.right
                    visible: current.code < 3
                    name: current.day ? "sun" : "moon"
                    color: current.day ? "#ffb127" : UI.Style.dark ? "#b6ddff" : "#627bbf"
                    size: (current.code === 0 ? 30 : 22) * sky.s
                }
                UI.Icon {
                    anchors.bottom: parent.bottom
                    visible: current.code !== 0
                    name: "cloud"
                    size: 28 * sky.s
                    color: UI.Style.dark ? "#deebff" : "#5380bd"
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                visible: !sky.small
                UI.Label { text: sky.temp; size: 14 * sky.s; font.weight: Font.DemiBold; color: UI.Style.inkStrong }
                UI.Label {
                    text: current.day && current.code === 1 ? qsTr("Mostly sunny") : current.condition
                    width: 112 * sky.s
                    elide: Text.ElideRight
                    size: 12 * sky.s
                    color: UI.Style.inkStrong
                }
            }
        }
    }
}
