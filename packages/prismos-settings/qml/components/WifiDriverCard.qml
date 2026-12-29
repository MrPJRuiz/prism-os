import QtQuick
import QtQuick.Layouts
import PrismOS.Settings
import PrismOS.UI as UI

// Broadcom's own Wi-Fi driver, offered at the top of Network and internet
// when the PC has a Broadcom chip the open drivers don't cover. Without it
// there is no Wi-Fi at all, so getting online another way comes first, unless
// the driver came with Prism OS (WifiDriver.local).
ColumnLayout {
    id: card

    Layout.fillWidth: true
    spacing: 10
    visible: WifiDriver.needed || WifiDriver.busy || WifiDriver.restartNeeded || WifiDriver.error.length > 0

    StatusCard {
        visible: !WifiDriver.restartNeeded
        iconName: "wifi"
        warning: !WifiDriver.busy
        spinning: WifiDriver.busy
        title: WifiDriver.busy ? WifiDriver.step : qsTr("Your Wi-Fi needs a driver")
        description: WifiDriver.busy ? qsTr("This takes a minute or two.")
            : WifiDriver.error.length > 0 ? WifiDriver.error
            : WifiDriver.local ? WifiDriver.chipName
            : qsTr("%1 needs Broadcom's own driver, which Prism OS can download for you. Get online first with a network cable or your phone's USB internet.").arg(WifiDriver.chipName)

        UI.Button {
            visible: !WifiDriver.busy
            kind: "primary"
            text: qsTr("Get driver")
            onClicked: WifiDriver.install()
        }
    }

    DriverKeyCard {
        id: key
        active: WifiDriver.installed && !WifiDriver.busy
    }

    UI.Card {
        Layout.fillWidth: true
        visible: !WifiDriver.busy && WifiDriver.restartNeeded && DriverKey.result !== "refused"

        Column {
            width: parent.width

            UI.SettingRow {
                iconName: "restart"
                title: qsTr("Restart to finish")
                description: qsTr("Wi-Fi starts after the restart.")

                UI.Button {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Restart now")
                    onClicked: WifiDriver.restart()
                }
            }
        }
    }
}
