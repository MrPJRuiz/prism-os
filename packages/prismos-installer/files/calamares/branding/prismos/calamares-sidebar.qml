/* Prism OS installer step list, the left side of the sheet.
 *
 * Calamares has one entry per module, more than people need to see, so
 * several modules share a step here. The ranges follow the sequence in
 * settings.conf and must change with it: notesqml@licence, welcomeq and
 * localeq (no page), keyboardq, partition, notesqml@encryption, then
 * summaryq, the install itself and finishedq.
 */
import io.calamares.ui 1.0
import io.calamares.core 1.0

import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Templates as T
import PrismOS.UI as UI
import PrismOS.Installer

Rectangle {
    id: sideBar

    // Calamares takes the panel's width from here (see setDimension()).
    implicitWidth: Screen.width < 1000 ? 214 : 260
    color: "#e8f1ff"
    topLeftRadius: 20
    bottomLeftRadius: 20

    readonly property int current: ViewManager.currentStepIndex
    readonly property int diskStep: 4
    readonly property int encryptionStep: 5
    readonly property int installStep: 8
    readonly property int finishedStep: 9
    readonly property var steps: [
        { label: qsTr("License"), first: 0, last: 0 },
        { label: qsTr("Before you start"), first: 1, last: 2 },
        { label: qsTr("Keyboard"), first: 3, last: 3 },
        { label: qsTr("Where to install"), first: 4, last: 4 },
        { label: qsTr("Encryption"), first: 5, last: 5 },
        { label: qsTr("Graphics"), first: 6, last: 6 },
        { label: qsTr("Install"), first: 7, last: 9 }
    ]

    Rectangle {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: 1
        color: Qt.rgba(0.06, 0.11, 0.25, 0.07)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: sideBar.width < 230 ? 14 : 22
        anchors.rightMargin: sideBar.width < 230 ? 14 : 22
        anchors.topMargin: 32
        anchors.bottomMargin: 26
        spacing: 28

        RowLayout {
            spacing: 12

            Image {
                source: "light-mark.png"
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                sourceSize: Qt.size(80, 80)
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
            }
            Text {
                text: qsTr("Install Prism OS")
                color: "#101d40"
                font.family: "Albert Sans"
                font.pixelSize: sideBar.width < 230 ? 14 : 18
                font.weight: UI.Style.weightSemiBold
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }

        ColumnLayout {
            spacing: 4
            Layout.fillWidth: true

            Repeater {
                model: sideBar.steps

                Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool isCurrent: sideBar.current >= modelData.first && sideBar.current <= modelData.last
                    // The finished page is the end of the last step: it is done then.
                    readonly property bool isDone: sideBar.current > modelData.last
                                                   || (sideBar.current === sideBar.finishedStep && modelData.last === sideBar.finishedStep
                                                       && Installer.finished !== null && !Installer.finished.failed)

                    Layout.fillWidth: true
                    height: sideBar.height >= 700 ? 48 : 39
                    radius: 8
                    color: isCurrent ? "#cfe2ff" : "transparent"
                    Accessible.role: Accessible.ListItem
                    Accessible.name: modelData.label

                    Rectangle {
                        visible: row.index < sideBar.steps.length - 1
                        x: 20
                        y: row.height / 2 + 11
                        height: row.height - 18
                        width: 1
                        color: row.isDone ? "#0864dc" : "#99afd1"
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 12

                        Rectangle {
                            Layout.preferredWidth: 22
                            Layout.preferredHeight: 22
                            radius: 11
                            color: row.isCurrent || row.isDone ? "#0864dc" : "#f4f8ff"
                            border.width: (row.isCurrent || row.isDone) ? 0 : 1.5
                            border.color: Qt.rgba(0.06, 0.11, 0.25, 0.45)

                            Text {
                                anchors.centerIn: parent
                                visible: !row.isDone
                                text: row.index + 1
                                color: row.isCurrent ? "#ffffff" : "#101d40"
                                font.family: "Albert Sans"
                                font.pixelSize: 13
                                font.weight: row.isCurrent ? UI.Style.weightBold : UI.Style.weightRegular
                            }
                            WIcon {
                                anchors.centerIn: parent
                                width: 12
                                height: 12
                                visible: row.isDone
                                strokeWidth: 3
                                stroke: "#ffffff"
                                path: "M5 12l5 5 9-10"
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: row.modelData.label
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            color: row.isCurrent ? "#101d40" : Qt.rgba(0.06, 0.11, 0.25, row.isDone ? 0.8 : 0.75)
                            font.family: "Albert Sans"
                            font.pixelSize: 15
                            font.weight: row.isCurrent ? UI.Style.weightSemiBold : UI.Style.weightRegular
                        }
                    }
                }
            }
        }

        Item {
            Layout.fillHeight: true
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 14

            SideLink {
                text: sideBar.current === sideBar.diskStep ? qsTr("Help choosing") : qsTr("Get help")
                iconPath: "M21 12a9 9 0 1 1-18 0a9 9 0 1 1 18 0 M9.5 9.5a2.5 2.5 0 1 1 3.5 2.3c-.6.3-1 .8-1 1.5v.7 M12 16.6v0.4"
                onClicked: help.openOn(sideBar.current === sideBar.diskStep ? "choosing"
                                       : sideBar.current === sideBar.encryptionStep ? "encryption" : "general")
            }

            // Only distribution developers run Calamares with -d, and they need a way into the debug window.
            SideLink {
                visible: typeof debug !== "undefined" && debug.enabled
                text: qsTr("Debug information")
                iconPath: "M4 6h16 M4 12h16 M4 18h10"
                onClicked: debug.toggle()
            }

            SideLink {
                visible: sideBar.current < sideBar.installStep
                text: qsTr("Quit")
                iconPath: "M6 6l12 12 M18 6L6 18"
                onClicked: sideBar.current === 0 ? Installer.quitNow() : ViewManager.quit()
            }
        }
    }

    // A link with an icon.
    component SideLink: T.AbstractButton {
        id: link
        property string iconPath

        Layout.fillWidth: true
        implicitHeight: Math.max(20, implicitContentHeight)
        // Qt hands the first link focus when the sheet is clicked, which
        // would show a ring nobody asked for; the pages hold the focus.
        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        Accessible.role: Accessible.Link

        contentItem: RowLayout {
            spacing: 8
            WIcon {
                Layout.preferredWidth: 15
                Layout.preferredHeight: 15
                strokeWidth: 2
                stroke: link.hovered ? "#103982" : UI.Style.accentText
                path: link.iconPath
            }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: link.text
                color: link.hovered ? "#103982" : UI.Style.accentText
                font.family: UI.Style.fontFamily
                font.letterSpacing: UI.Style.tracking(13)
                font.pixelSize: 15
            }
        }
    }

    HelpWindow { id: help }
}
