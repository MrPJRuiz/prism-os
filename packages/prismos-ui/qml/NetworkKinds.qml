import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

// Home, Work or Public, with a line saying what each lets happen: the
// question asked when a PC joins a new network (prismos-system-dialogs), the
// same one during first setup, and Settings > Firewall, so all three always
// say the same. `value` is the kind in force ("home", "work", "public", or
// empty for none); a pick only says so through `picked`, because the change
// can still be turned down at the password.
ColumnLayout {
    id: control

    property string value
    // The kind being saved, which shows a spinner.
    property string busy
    readonly property string question: qsTr("Is this your home, work or a public network?")
    signal picked(string kind)

    spacing: 8

    function takeFocus() {
        for (let i = 0; i < kinds.count; i++) {
            const item = kinds.itemAt(i);
            if (item.chosen || (control.value.length === 0 && i === 0)) {
                item.forceActiveFocus(Qt.OtherFocusReason);
                return;
            }
        }
    }

    Repeater {
        id: kinds
        model: [
            { kind: "home", icon: "home", title: qsTr("Home"),
              text: qsTr("You trust the devices here. Find printers and screens, share files and link your phone.") },
            { kind: "work", icon: "briefcase", title: qsTr("Work"),
              text: qsTr("Find and use printers and shared folders. This PC shares nothing of its own unless you turn it on.") },
            { kind: "public", icon: "globe", title: qsTr("Public"),
              text: qsTr("Cafés, hotels and anywhere else. This PC stays hidden and doesn't look for other devices.") }
        ]

        T.AbstractButton {
            id: row

            required property var modelData
            required property int index
            readonly property bool chosen: control.value === modelData.kind

            Layout.fillWidth: true
            implicitHeight: Math.max(56, words.implicitHeight + 20)
            hoverEnabled: true
            focusPolicy: Qt.StrongFocus
            enabled: control.enabled && control.busy.length === 0
            opacity: enabled || control.busy === modelData.kind ? 1 : 0.55
            Accessible.role: Accessible.RadioButton
            Accessible.name: modelData.title
            Accessible.description: modelData.text
            Accessible.checked: chosen
            onClicked: {
                if (!chosen) {
                    control.picked(modelData.kind);
                }
            }
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            Keys.onUpPressed: if (index > 0) kinds.itemAt(index - 1).forceActiveFocus(Qt.TabFocusReason)
            Keys.onDownPressed: if (index < kinds.count - 1) kinds.itemAt(index + 1).forceActiveFocus(Qt.TabFocusReason)

            background: Rectangle {
                radius: Style.radiusMd
                color: row.chosen ? Style.accentTint : row.down ? Style.surfacePressed : row.hovered ? Style.surfaceHover : Style.surfaceRest
                border.width: row.chosen ? 2 : 1
                border.color: row.chosen ? Style.accent : Style.borderGlass
                Behavior on color {
                    ColorAnimation { duration: Style.hoverDuration }
                }

                FocusRing {
                    visible: row.visualFocus
                    targetRadius: Style.radiusMd
                }
            }

            contentItem: Item {
                Icon {
                    id: picture
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !spinner.visible
                    name: row.modelData.icon
                    size: 20
                    color: row.chosen ? Style.accentText : Style.ink
                }

                Spinner {
                    id: spinner
                    anchors.centerIn: picture
                    visible: control.busy === row.modelData.kind
                    size: 18
                }

                ColumnLayout {
                    id: words
                    anchors.left: parent.left
                    anchors.leftMargin: 48
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Label {
                        Layout.fillWidth: true
                        text: row.modelData.title
                        size: 13
                        font.weight: Style.weightSemiBold
                    }

                    Label {
                        Layout.fillWidth: true
                        text: row.modelData.text
                        size: 12
                        color: Style.inkMuted
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                }
            }
        }
    }
}
