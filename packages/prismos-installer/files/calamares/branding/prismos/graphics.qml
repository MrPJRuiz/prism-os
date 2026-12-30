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
    subtitle: plan.pending ? qsTr("Checking graphics and Secure Boot…")
              : plan.error ? qsTr("The hardware check did not finish. Retry before installing.")
              : plan.uncertain ? qsTr("Secure Boot validation could not be confirmed. Prism will sign the kernel and drivers and request key enrollment.")
              : !plan.beta ? qsTr("This image uses the Debian kernel and built-in graphics drivers.")
              : hasNvidia && !plan.nvidia ? qsTr("NVIDIA 620 does not support every NVIDIA card here. Linux 7.4 will use built-in drivers for all cards.")
              : !gpus.length ? qsTr("No graphics adapters detected. Linux 7.4 will check again at startup.")
              : qsTr("Prism will install Linux 7.4 Final and set up graphics automatically.")
    gap: 12

    component Detail: Text {
        Layout.fillWidth: true
        font.family: UI.Style.fontFamily
        font.pixelSize: 15
        color: "#101d40"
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
            color: "#e1eeff"
            Text {
                anchors.centerIn: parent
                text: parent.parent.number
                font.family: UI.Style.fontFamily
                font.pixelSize: 14
                font.weight: Font.DemiBold
                color: "#1456a2"
            }
        }
        Detail {
            text: parent.instruction
            textFormat: Text.StyledText
        }
    }

    Controls.Button {
        visible: !!page.plan.error
        text: qsTr("Retry hardware check")
        onClicked: Installer.retryGraphics()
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
                color: "#f5f9ff"
                border.color: "#c2d5ef"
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
                            color: "#415174"
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 2
                        spacing: 3
                        Detail {
                            text: qsTr("Driver")
                            font.pixelSize: 12
                            color: "#415174"
                        }
                        Detail {
                            text: card.modelData.driver || qsTr("No confirmed driver")
                            color: card.modelData.driver ? "#0055ae" : "#904200"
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
        color: "#fff6e7"
        border.color: "#d39c4b"
        radius: UI.Style.radiusMd
        ColumnLayout {
            id: codePanel
            anchors.fill: parent
            anchors.margins: 16
            spacing: 6
            Detail {
                text: page.plan.uncertain ? qsTr("Write down this one-time enrollment code.")
                                          : qsTr("Secure Boot is on. Write down this one-time code.")
                color: "#904200"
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
        color: "#38486a"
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
            color: saved.checked ? "#0864dc" : "#ffffff"
            border.width: saved.visualFocus ? 2 : 1
            border.color: saved.visualFocus || saved.hovered ? "#904200" : "#0864dc"
            Text {
                anchors.centerIn: parent
                text: saved.checked ? "✓" : ""
                color: "#ffffff"
                font.pixelSize: 16
            }
        }
        visible: page.secure
        Layout.fillWidth: true
        text: qsTr("I saved my enrollment code")
        checked: Installer.graphicsSaved
        onToggled: Installer.graphicsSaved = checked
        palette.windowText: "#101d40"
        palette.text: "#101d40"
        font.pixelSize: 15
        font.weight: Font.DemiBold
    }
    Item { Layout.fillHeight: true }
}
