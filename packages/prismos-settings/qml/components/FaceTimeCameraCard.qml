import QtQuick
import QtQuick.Layouts
import PrismOS.UI as UI
import PrismOS.Settings

// A Mac's FaceTime HD camera, at the top of Devices while it is being set
// up or needs a restart, and with Remove driver once it is installed. Linux
// has no driver for it and it needs Apple's own firmware, so Prism OS
// fetches both when asked; the camera's row in the list asks.
ColumnLayout {
    id: card

    Layout.fillWidth: true
    spacing: 10
    visible: FaceTimeCamera.busy || FaceTimeCamera.error.length > 0 || FaceTimeCamera.restartNeeded
        || (FaceTimeCamera.present && FaceTimeCamera.installed)

    StatusCard {
        visible: !FaceTimeCamera.restartNeeded && (FaceTimeCamera.busy || FaceTimeCamera.error.length > 0)
        iconName: "camera"
        warning: !FaceTimeCamera.busy
        spinning: FaceTimeCamera.busy
        title: FaceTimeCamera.busy ? FaceTimeCamera.step : qsTr("FaceTime HD camera")
        description: FaceTimeCamera.busy ? qsTr("This takes a minute or two.") : FaceTimeCamera.error

        UI.Button {
            visible: !FaceTimeCamera.busy && !FaceTimeCamera.installed
            kind: "primary"
            text: qsTr("Try again")
            onClicked: FaceTimeCamera.install()
        }
    }

    DriverKeyCard {
        id: key
        active: FaceTimeCamera.installed && !FaceTimeCamera.busy && !FaceTimeCamera.working
    }

    UI.Card {
        Layout.fillWidth: true
        visible: !FaceTimeCamera.busy && (FaceTimeCamera.restartNeeded || key.waiting) && DriverKey.result !== "refused"

        Column {
            width: parent.width

            UI.SettingRow {
                iconName: "restart"
                title: qsTr("Restart to finish")
                description: qsTr("The camera starts after the restart.")

                UI.Button {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Restart now")
                    onClicked: FaceTimeCamera.restart()
                }
            }
        }
    }

    UI.Card {
        Layout.fillWidth: true
        visible: FaceTimeCamera.installed && !FaceTimeCamera.busy && !FaceTimeCamera.restartNeeded

        Column {
            width: parent.width

            UI.SettingRow {
                iconName: "camera"
                title: qsTr("FaceTime HD camera")
                description: key.waiting ? ""
                    : FaceTimeCamera.working
                    ? qsTr("Ready. Your apps can use the camera now.")
                    : qsTr("Driver installed, but the camera didn't start. Restart your Mac to try again.")

                UI.Button {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Remove driver")
                    onClicked: FaceTimeCamera.remove()
                }
            }
        }
    }
}
