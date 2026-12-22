import QtQuick
import QtQuick.Layouts
import PrismOS.Settings
import PrismOS.UI as UI

// Secure Boot: a driver built on this PC loads only once the firmware trusts
// the key that signed it, approved on its blue screen at the next restart.
// Shows the code and each step there, and after a restart that did not get
// the key approved, what happened. Shared by the pages of every such driver
// (NVIDIA, the Xbox Wireless Adapter, Broadcom Wi-Fi, the FaceTime camera).
ColumnLayout {
    id: card

    // The driver is installed and its page isn't busy with it.
    property bool active: false
    readonly property bool waiting: active && DriverKey.waiting
    readonly property string shownCode: DriverKey.code.length === 8 ? DriverKey.code.substring(0, 4) + " " + DriverKey.code.substring(4) : DriverKey.code

    Layout.fillWidth: true
    spacing: 10
    visible: waiting

    function bold(words) {
        return "<b>" + words + "</b>";
    }

    Timer {
        interval: 2000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: DriverKey.refresh()
    }

    AcNotice {
        visible: DriverKey.result.length > 0
        tone: "warning"
        lead: qsTr("The key was not approved.")
        text: DriverKey.result === "refused" ? qsTr("The firmware could not be asked to trust the key. Try again after a restart.")
            : DriverKey.result === "unseen" ? qsTr("The blue screen did not appear at the last restart, so the driver is still off. Restart once more and watch the screen from the start.")
            : qsTr("The blue screen timed out, was closed or did not get the right code at the last restart, so the driver is still off. It comes back at the next restart.")
    }

    UI.Card {
        Layout.fillWidth: true
        visible: DriverKey.code.length > 0
        padding: 18

        ColumnLayout {
            width: parent.width
            spacing: 14

            UI.Label {
                Layout.fillWidth: true
                text: qsTr("One more step at the next restart")
                font.weight: UI.Style.weightSemiBold
                wrapMode: Text.WordWrap
                Accessible.role: Accessible.Heading
            }

            UI.Label {
                Layout.fillWidth: true
                text: qsTr("Secure Boot is on, so this PC has to trust the key that signed the driver. You approve it once, on a blue screen before Prism OS starts.")
                wrapMode: Text.WordWrap
                color: UI.Style.inkMuted
            }

            AcCodeBoxes {
                code: DriverKey.code
            }

            GridLayout {
                Layout.fillWidth: true
                // The picture goes under the steps in a narrow window.
                columns: width > 660 ? 2 : 1
                columnSpacing: 24
                rowSpacing: 14

                AcSteps {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    title: qsTr("What to do on the blue screen")
                    lines: [
                        qsTr("When the blue screen appears, %1. It waits 10 seconds, then carries on without you.").arg(card.bold(qsTr("press any key"))),
                        qsTr("Choose %1, then %2, then %3.").arg(card.bold("Enroll MOK")).arg(card.bold("Continue")).arg(card.bold("Yes")),
                        qsTr("Type your code, %1, and press Enter. Nothing shows as you type.").arg(card.bold(card.shownCode)),
                        qsTr("Choose %1. Prism OS then starts as usual.").arg(card.bold("Reboot"))
                    ]
                    note: qsTr("Use the arrow keys and Enter. The mouse does not work there. Take a photo of this page first.")
                }

                AcBlueScreen {}
            }

            UI.Label {
                Layout.fillWidth: true
                text: qsTr("Don't press Enter while %1 is highlighted, as it skips this step. Type the code without the space, in small letters, with Caps Lock off.").arg("Continue boot")
                size: 13
                color: UI.Style.inkMuted
                wrapMode: Text.WordWrap
            }
        }
    }

    AcNotice {
        visible: DriverKey.result === "refused" || DriverKey.tries > 1
        tone: "info"
        text: qsTr("If it keeps failing, you can do without the driver, or turn Secure Boot off in your PC's firmware settings. The driver then works without the key, but your PC no longer checks the software it starts from.")
    }
}
