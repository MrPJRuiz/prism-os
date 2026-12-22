import QtQuick
import QtQuick.Layouts
import PrismOS.Settings
import PrismOS.UI as UI

// The Xbox Wireless Adapter, at the top of Game controllers when one is
// plugged in or its driver is installed. Linux has no driver for it and it
// needs Microsoft's own firmware, so Prism OS fetches both when asked.
ColumnLayout {
    id: card

    readonly property bool needsDriver: XboxAdapter.present && !XboxAdapter.installed

    Layout.fillWidth: true
    spacing: 10
    visible: XboxAdapter.present || XboxAdapter.installed || XboxAdapter.busy || XboxAdapter.error.length > 0

    Timer {
        interval: 2000
        repeat: true
        running: !XboxAdapter.busy
        onTriggered: XboxAdapter.refresh()
    }

    StatusCard {
        visible: !XboxAdapter.restartNeeded && (XboxAdapter.busy || XboxAdapter.error.length > 0 || card.needsDriver)
        iconName: "games"
        warning: !XboxAdapter.busy
        spinning: XboxAdapter.busy
        title: XboxAdapter.busy ? XboxAdapter.step
            : XboxAdapter.installed ? qsTr("Xbox Wireless Adapter")
            : qsTr("Your Xbox Wireless Adapter needs a driver")
        description: XboxAdapter.busy ? qsTr("This takes a minute or two.")
            : XboxAdapter.error.length > 0 ? XboxAdapter.error
            : qsTr("Prism OS can download it for you. The adapter also needs its own software, which comes from Microsoft.")

        UI.Button {
            visible: !XboxAdapter.busy && !XboxAdapter.installed
            kind: "primary"
            text: qsTr("Get driver")
            onClicked: XboxAdapter.install()
        }
    }

    DriverKeyCard {
        id: key
        active: XboxAdapter.installed && !XboxAdapter.busy && !XboxAdapter.working
    }

    UI.Card {
        Layout.fillWidth: true
        visible: !XboxAdapter.busy && (XboxAdapter.restartNeeded || key.waiting) && DriverKey.result !== "refused"

        Column {
            width: parent.width

            UI.SettingRow {
                iconName: "restart"
                title: qsTr("Restart to finish")
                description: qsTr("The adapter starts after the restart.")

                UI.Button {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Restart now")
                    onClicked: XboxAdapter.restart()
                }
            }
        }
    }

    UI.Card {
        Layout.fillWidth: true
        visible: XboxAdapter.installed && !XboxAdapter.busy && !XboxAdapter.restartNeeded

        Column {
            width: parent.width

            UI.SettingRow {
                iconName: "games"
                title: qsTr("Xbox Wireless Adapter")
                description: key.waiting ? ""
                    : XboxAdapter.working
                    ? qsTr("Ready. To connect a controller, press the button on the adapter, then hold the pair button on the controller until its Xbox button flashes fast.")
                    : XboxAdapter.present ? qsTr("Unplug the adapter and plug it back in to start it.")
                    : qsTr("Driver installed. Plug in the adapter to use it.")

                UI.Button {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Remove driver")
                    onClicked: XboxAdapter.remove()
                }
            }
        }
    }
}
