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

    title: qsTr("Graphics")
    subtitle: plan.error ? qsTr("Unable to check Secure Boot. Restart the installer before continuing.")
              : !plan.beta ? qsTr("This image uses the Debian kernel and built-in graphics drivers.")
              : plan.nvidia ? qsTr("Prism will install Linux 7.4 Final and the NVIDIA 620 driver automatically.")
              : hasNvidia ? qsTr("NVIDIA 620 does not support every card in this PC. Linux 7.4 Final will use built-in drivers.")
              : qsTr("Prism will install Linux 7.4 Final with built-in graphics drivers.")
    gap: 16

    component Detail: Text {
        Layout.fillWidth: true
        font.family: UI.Style.fontFamily
        font.pixelSize: 15
        color: "#eef1f8"
        wrapMode: Text.WordWrap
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
