/* Licence (InstallerLicence.dc), a notesqml step and the first page. It says
 * in plain words that Prism OS is GPL software with no warranty and that its
 * makers are not liable, and the person ticks the box before going on.
 * Being first, it is also where the language can be changed, for anyone
 * who missed the USB start-up menu.
 *
 * The tick lives in Installer.licenceAccepted, so it starts clear on every
 * run and is still ticked after Back. Continue in the footer waits for it,
 * and the prismoslicence job, first in the install, refuses to touch the
 * disk unless prismosLicenceAccepted is in global storage.
 */
import io.calamares.core 1.0
import io.calamares.ui 1.0
import PrismOS.Installer
import PrismOS.UI as UI

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

WPage {
    id: page

    gap: height > 580 ? 14 : 6

    function store() {
        Global.insert("prismosLicenceAccepted", Installer.licenceAccepted);
    }
    function onActivate() { store(); }
    function onLeave() { store(); }

    Connections {
        target: Installer
        function onLicenceAcceptedChanged() { page.store(); }
    }

    Item {
        Layout.fillWidth: true
        implicitHeight: Math.max(118, Math.min(page.height * (page.height < 480 ? 0.30 : 0.41), width * 0.49))
        Image {
            anchors.fill: parent
            source: "refraction-light.png"
            fillMode: Image.PreserveAspectCrop
            clip: true
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.65; color: "#00ffffff" }
                GradientStop { position: 1; color: "#ffffff" }
            }
        }
        Text {
            anchors.left: parent.left
            anchors.leftMargin: 22
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -12
            width: parent.width * 0.48
            text: qsTr("Welcome to Prism OS")
            wrapMode: Text.WordWrap
            color: "#101d40"
            font.family: "Albert Sans"
            font.pixelSize: Math.min(52, parent.width * 0.067, parent.height * 0.235)
            font.weight: 650
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: qsTr("Free software, no warranty")
            color: "#101d40"
            font.family: UI.Style.fontFamily
            font.pixelSize: page.width > 620 ? 28 : 21
            font.weight: 650
            wrapMode: Text.WordWrap
        }
        UI.Button {
            visible: Language.available.length > 0
            iconName: "globe"
            dropDown: true
            text: Language.current.name || ""
            accessKeys: false
            Accessible.name: qsTr("Language, %1").arg(text)
            onClicked: languageWindow.open()
        }
    }

    Text {
        Layout.fillWidth: true
        text: qsTr("You can use, change and share Prism OS under the GNU GPL v3 or later. Back up your files before installing. To the extent allowed by law, contributors are not liable for losses.")
        color: "#213154"
        font.family: UI.Style.fontFamily
        font.pixelSize: page.height < 480 ? 13 : 15
        lineHeight: 1.25
        wrapMode: Text.WordWrap
    }

    WButton {
        quiet: true
        textColor: "#0864dc"
        Layout.leftMargin: -10
        text: qsTr("Read the full license") + " ↗"
        onClicked: licenceWindow.openAtWarranty()
    }

    Text {
        Layout.fillWidth: true
        text: qsTr("Other software has its own terms. Windows mode requires your own Windows license.")
        color: UI.Style.inkMuted
        font.family: UI.Style.fontFamily
        font.letterSpacing: UI.Style.tracking(12)
        font.pixelSize: 12
        lineHeight: 1.25
        wrapMode: Text.WordWrap
    }

    // The whole panel ticks the box, as a label does; the box itself takes
    // the keyboard focus, and Space ticks it.
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: acceptRow.implicitHeight + 14
        radius: UI.Style.radiusMd
        color: "transparent"
        border.width: 0
        border.color: Qt.rgba(0.03, 0.39, 0.86, 0.4)

        // Under the row, so a click on the box itself reaches only the box.
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Installer.licenceAccepted = !Installer.licenceAccepted
        }

        RowLayout {
            id: acceptRow
            anchors.fill: parent
            anchors.leftMargin: 2
            anchors.rightMargin: 18
            spacing: 14

            UI.CheckBox {
                id: tick
                Layout.alignment: Qt.AlignVCenter
                checked: Installer.licenceAccepted
                Accessible.name: acceptText.text
                onToggled: {
                    Installer.licenceAccepted = checked;
                    checked = Qt.binding(() => Installer.licenceAccepted);
                }
            }
            Text {
                id: acceptText
                Layout.fillWidth: true
                text: qsTr("I understand and accept these terms. I install Prism OS at my own risk.")
                color: UI.Style.ink
                font.family: UI.Style.fontFamily
                font.letterSpacing: UI.Style.tracking(14)
                font.pixelSize: 14
                lineHeight: 1.25
                wrapMode: Text.WordWrap
            }
        }
    }

    Item { Layout.fillHeight: true }

    LicenceWindow { id: licenceWindow }
    LanguageWindow { id: languageWindow }
}
