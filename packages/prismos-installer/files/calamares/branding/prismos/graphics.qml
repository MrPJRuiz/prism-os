import PrismOS.Installer
import PrismOS.UI as UI
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls

WPage {
    id: page
    readonly property var plan: Installer.graphics
    readonly property bool secure: !!plan.secure
    readonly property bool hasNvidia: (plan.cards || []).length > 0
    readonly property var gpus: plan.gpus || []

    title: qsTr("Graphics")
    subtitle: plan.error ? qsTr("Unable to check graphics or Secure Boot. Restart the installer before continuing.")
              : !plan.beta ? qsTr("This image uses the Debian kernel and built-in graphics drivers.")
              : hasNvidia && !plan.nvidia ? qsTr("NVIDIA 620 does not support every NVIDIA card here. Linux 7.4 will use built-in drivers for all cards.")
              : !gpus.length ? qsTr("No graphics adapters detected. Linux 7.4 will check again at startup.")
              : qsTr("Prism will install Linux 7.4 Final and set up graphics automatically.")
    gap: 12

    component Detail: Text {
        Layout.fillWidth: true
        font.family: UI.Style.fontFamily
        font.pixelSize: 15
        color: "#eef1f8"
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
    }

    component Step: RowLayout {
        required property int number
        required property string instruction
        Layout.fillWidth: true
        spacing: 12
        Rectangle {
            implicitWidth: 26
            implicitHeight: 26
            radius: 13
            color: "#293d59"
            Text {
                anchors.centerIn: parent
                text: parent.parent.number
                font.family: UI.Style.fontFamily
                font.pixelSize: 14
                font.weight: Font.DemiBold
                color: "#b9d8ff"
            }
        }
        Detail {
            text: parent.instruction
            textFormat: Text.StyledText
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 6
        visible: page.gpus.length > 0
        Repeater {
            model: page.gpus
            delegate: Rectangle {
                id: card
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: details.implicitHeight + 20
                radius: UI.Style.radiusMd
                color: "#192638"
                border.color: "#354862"
                RowLayout {
                    id: details
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 14
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 3
                        spacing: 3
                        Detail {
                            text: card.modelData.name
                            font.weight: Font.DemiBold
                        }
                        Detail {
                            text: card.modelData.slot
                            font.family: "monospace"
                            font.pixelSize: 12
                            color: "#adbfd8"
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 2
                        spacing: 3
                        Detail {
                            text: qsTr("Driver")
                            font.pixelSize: 12
                            color: "#adbfd8"
                        }
                        Detail {
                            text: card.modelData.driver || qsTr("No confirmed driver")
                            color: card.modelData.driver ? "#abd3ff" : "#ffda93"
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }
    }

    Detail {
        visible: !!page.plan.beta && !page.secure
        text: qsTr("Secure Boot is off. No enrollment code is needed.")
    }

    Rectangle {
        Layout.fillWidth: true
        visible: page.secure
        implicitHeight: codePanel.implicitHeight + 32
        color: "#342c21"
        border.color: "#bb904f"
        radius: UI.Style.radiusMd
        ColumnLayout {
            id: codePanel
            anchors.fill: parent
            anchors.margins: 16
            spacing: 6
            Detail {
                text: qsTr("Secure Boot is on. Write down this one-time code.")
                color: "#ffda93"
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }
            Detail {
                text: page.plan.code || ""
                font.family: "monospace"
                font.pixelSize: 34
                font.letterSpacing: 5
                font.weight: Font.DemiBold
                Accessible.name: qsTr("Enrollment code") + " " + text.split("").join(" ")
            }
            Detail {
                text: page.plan.nvidia ? qsTr("Use this code once to approve both Linux 7.4 and the NVIDIA driver.")
                                       : qsTr("Use this code to approve Linux 7.4 on this PC.")
            }
        }
    }

    ColumnLayout {
        visible: page.secure
        Layout.fillWidth: true
        spacing: 10
        Detail {
            text: qsTr("After installation, on the blue MOK screen")
            font.pixelSize: 18
            font.weight: Font.DemiBold
        }
        Step { number: 1; instruction: qsTr("Press <b>any key within 30 seconds</b> to open MOK management.") }
        Step { number: 2; instruction: qsTr("Use the arrow keys and Enter to choose <b>Enroll MOK → Continue → Yes</b>.") }
        Step { number: 3; instruction: qsTr("At <b>Password</b>, type the 8 digits above. Press <b>Enter</b>, then choose <b>Reboot</b>.") }
    }
    Detail {
        visible: page.secure
        color: "#bdc9dc"
        text: qsTr("Skipping starts Prism with the signed Debian kernel.\nFor a new code, open Terminal and run sudo prism-enroll.")
    }
    Controls.CheckBox {
        id: saved
        indicator: Rectangle {
            implicitWidth: 21
            implicitHeight: 21
            x: saved.leftPadding
            y: (saved.height - height) / 2
            radius: 5
            color: saved.checked ? "#98bcff" : "#121720"
            border.width: saved.visualFocus ? 2 : 1
            border.color: saved.visualFocus || saved.hovered ? "#ffda93" : "#98bcff"
            Text {
                anchors.centerIn: parent
                text: saved.checked ? "✓" : ""
                color: "#121720"
                font.pixelSize: 16
            }
        }
        visible: page.secure
        Layout.fillWidth: true
        text: qsTr("I saved my enrollment code")
        checked: Installer.graphicsSaved
        onToggled: Installer.graphicsSaved = checked
        palette.windowText: "#eef1f8"
        palette.text: "#eef1f8"
        font.pixelSize: 15
        font.weight: Font.DemiBold
    }
    Item { Layout.fillHeight: true }
}
