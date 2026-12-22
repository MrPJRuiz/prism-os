import QtQuick
import QtQuick.Layouts

// One quiet line where a public network is why other devices don't show up:
// the Wi-Fi flyout, Files' Network page and the printer pages. It is only
// there while everything this PC is on is public, and Change goes to the
// firewall's page in Settings. Settings itself, already open, sets
// `launches` to false and answers `changeAsked`.
RowLayout {
    id: note

    property bool launches: true
    property alias path: trust.path
    readonly property bool needed: trust.isPublic
    signal changeAsked()

    visible: needed
    spacing: 4

    NetworkTrust {
        id: trust
    }

    Label {
        Layout.fillWidth: true
        Layout.maximumWidth: Math.ceil(implicitWidth)
        text: qsTr("This network is treated as public.")
        size: 12
        color: Style.inkMuted
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }

    LinkButton {
        text: qsTr("Change")
        size: 12
        onClicked: {
            if (note.launches) {
                System.run("prismos-settings", ["--page", "firewall"]);
            }
            note.changeAsked();
        }
    }

    Item {
        Layout.fillWidth: true
    }
}
