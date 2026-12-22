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
              : plan.beta ? qsTr("The installer selected these settings for your hardware.")
              : qsTr("This image uses the Debian kernel and built-in graphics drivers.")
    gap: 14

    component Detail: Text {
        Layout.fillWidth: true
        font.family: UI.Style.fontFamily
        font.pixelSize: 15
        color: UI.Style.ink
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }

    Rectangle {
        Layout.fillWidth: true
        visible: !!page.plan.beta
        implicitHeight: rows.implicitHeight + 36
        color: UI.Style.accentTint
        border.color: UI.Style.accentBorder
        radius: UI.Style.radiusMd

        ColumnLayout {
            id: rows
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            Detail {
                font.weight: Font.DemiBold
                text: qsTr("Linux 7.4 Final  ·  Beta")
            }
            Detail {
                text: page.plan.nvidia ? qsTr("NVIDIA detected. The compatible NVIDIA 620 driver will be installed automatically.")
                    : page.hasNvidia ? qsTr("The bundled NVIDIA driver does not support every card in this PC. Prism will use built-in drivers.")
                    : qsTr("Prism will use the graphics drivers included with Linux.")
            }
            Detail {
                color: UI.Style.inkMuted
                text: page.secure ? qsTr("Secure Boot is on. Save this one-time enrollment code.")
                                  : qsTr("Secure Boot is off. No enrollment code is needed.")
            }
            Detail {
                visible: page.secure
                text: page.plan.code || ""
                font.family: "monospace"
                font.pixelSize: 32
                font.letterSpacing: 5
                font.weight: Font.DemiBold
                Accessible.name: qsTr("Enrollment code") + " " + text
            }
        }
    }

    Detail {
        visible: page.secure
        text: qsTr("After restarting, press a key within 30 seconds. Choose Enroll MOK → Continue → Yes. Enter the code once, then reboot.")
    }
    Detail {
        visible: page.secure
        color: UI.Style.inkMuted
        text: qsTr("If you skip enrollment, Prism starts with the signed Debian kernel. Run sudo prism-enroll in Terminal to try again.")
    }
    Controls.CheckBox {
        id: saved
        visible: page.secure
        Layout.fillWidth: true
        text: qsTr("I saved my enrollment code")
        checked: Installer.graphicsSaved
        onToggled: Installer.graphicsSaved = checked
        palette.windowText: UI.Style.ink
        palette.text: UI.Style.ink
    }
}
