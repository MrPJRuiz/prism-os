/* Finished (InstallerDone.dc). Restart now, the only button, is in the
 * footer (calamares-navigation.qml); it waits until the recovery key is
 * saved to a USB stick or written down, because the key exists nowhere else:
 * it is never written to the installed disk. If the install failed, the
 * page shows where it stopped instead.
 */
import io.calamares.core 1.0
import io.calamares.ui 1.0
import PrismOS.Installer
import PrismOS.UI as UI

import QtQuick
import QtQuick.Layouts

Item {
    id: page

    readonly property bool failed: config.failed
    property bool enrollmentDeferred: false
    property bool keptOther: false
    property bool keptWindows: false
    property bool keyAdded: false
    property bool keyAsked: false
    property bool wroteDown: false
    property bool choosingDrive: false
    property string saveProblem: ""
    readonly property bool keyPending: keyAdded && !Installer.keySaved
    readonly property bool needsMok: !failed && !enrollmentDeferred && !!Installer.graphics.secure
    readonly property bool showMok: needsMok && !keyPending && /^[0-9]{8}$/.test(Installer.graphics.code || "")

    // A failed install must never restart on its own when the window closes.
    function holdRestartIfFailed() {
        if (failed)
            config.restartNowWanted = false;
    }
    onFailedChanged: holdRestartIfFailed()
    Component.onCompleted: {
        Installer.finished = config;
        holdRestartIfFailed();
    }

    function onActivate() {
        enrollmentDeferred = Installer.enrollmentDeferred();
        var plan = Global.value("prismosPlan") || {};
        keptOther = plan.mode !== "erase" && (plan.other || "") !== "";
        keptWindows = plan.other === "Windows";
        keyAsked = !!Global.value("prismosRecovery");
        keyAdded = keyAsked && !!Global.value("prismosRecoveryAdded");
        holdRestartIfFailed();
    }

    Flickable {
        visible: !page.failed
        anchors.fill: parent
        contentHeight: Math.max(height, success.implicitHeight + 16)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ColumnLayout {
        id: success
        anchors.centerIn: parent
        width: Math.min(page.width, 600)
        spacing: page.needsMok ? 10 : 22

        Image {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: page.needsMok ? 48 : 96
            Layout.preferredHeight: page.needsMok ? 48 : 96
            source: "mark-large.png"
            sourceSize: Qt.size(192, 192)
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
        }
        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: qsTr("Prism OS is installed")
            color: UI.Style.ink
            font.family: UI.Style.fontFamily
            font.pixelSize: 30
            font.weight: UI.Style.weightSemiBold
            font.letterSpacing: -0.3
        }
        MokGuide {
            visible: page.showMok
            Layout.fillWidth: true
            code: page.showMok ? Installer.graphics.code : ""
        }
        Text {
            visible: !page.needsMok || (!page.keyPending && !page.showMok)
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.min(460, page.width)
            horizontalAlignment: Text.AlignHCenter
            // Remove everything starts the installer from the PC's own disk,
            // so there is no USB stick to take out.
            text: page.enrollmentDeferred || page.needsMok
                  ? qsTr("Enrollment needs another try. Restart with the signed Debian kernel, finish setup and run sudo prism-enroll in Terminal for a new code.")
                  : Installer.startMode === "recovery"
                  ? qsTr("Restart now. Next you'll create your account and join Wi-Fi.")
                  : page.keptOther
                  ? qsTr("Remove the USB stick, then restart. Next you'll create your account, join Wi-Fi and bring your files across.")
                  : qsTr("Remove the USB stick, then restart. Next you'll create your account and join Wi-Fi.")
            color: Qt.rgba(232 / 255, 236 / 255, 248 / 255, 0.82)
            font.family: UI.Style.fontFamily
            font.letterSpacing: UI.Style.tracking(15)
            font.pixelSize: 15
            lineHeight: 1.55
            wrapMode: Text.WordWrap
        }

        // The recovery key, until it is saved or written down.
        Rectangle {
            visible: page.keyPending
            Layout.fillWidth: true
            implicitHeight: keyCard.implicitHeight + 36
            radius: UI.Style.radiusMd
            color: UI.Style.accentTint
            border.width: 1
            border.color: UI.Style.accentBorder

            ColumnLayout {
                id: keyCard
                anchors.fill: parent
                anchors.margins: 18
                spacing: 10

                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: qsTr("Your recovery key")
                    color: UI.Style.ink
                    font.family: UI.Style.fontFamily
                    font.letterSpacing: UI.Style.tracking(14)
                    font.pixelSize: 14
                    font.weight: UI.Style.weightSemiBold
                }
                Text {
                    Layout.fillWidth: true
                    text: Installer.recoveryKey
                    color: UI.Style.inkStrong
                    font.family: "monospace"
                    font.pixelSize: 19
                    font.letterSpacing: 1
                }
                Text {
                    Layout.fillWidth: true
                    text: qsTr("It unlocks the disk if you forget your disk password. This is the only time it is shown, and it is not kept on this computer.")
                    color: UI.Style.inkStatus
                    font.family: UI.Style.fontFamily
                    font.letterSpacing: UI.Style.tracking(12)
                    font.pixelSize: 12
                    lineHeight: 1.4
                    wrapMode: Text.WordWrap
                }
                // Side by side, or one under the other where the words are long.
                Flow {
                    Layout.fillWidth: true
                    visible: !page.choosingDrive
                    spacing: 10
                    UI.Button {
                        kind: "primary"
                        text: qsTr("Save to a USB stick")
                        onClicked: {
                            page.saveProblem = "";
                            Installer.refreshDrives();
                            page.choosingDrive = true;
                        }
                    }
                    UI.Button {
                        text: qsTr("I've written it down")
                        onClicked: {
                            page.wroteDown = true;
                            Installer.keySaved = true;
                        }
                    }
                }
                ColumnLayout {
                    visible: page.choosingDrive
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        Layout.fillWidth: true
                        text: Installer.drives.length === 0
                              ? qsTr("Plug in a USB stick, then press Look again.")
                              //: Followed by a button for each USB drive.
                              : qsTr("Save it on:")
                        wrapMode: Text.WordWrap
                        color: UI.Style.inkStatus
                        font.family: UI.Style.fontFamily
                        font.letterSpacing: UI.Style.tracking(12)
                        font.pixelSize: 12
                    }
                    Repeater {
                        model: Installer.drives
                        delegate: UI.Button {
                            required property var modelData
                            //: The name of a USB drive and its size.
                            text: qsTr("%1 (%2)").arg(modelData.name).arg(modelData.size)
                            onClicked: {
                                page.saveProblem = Installer.saveKey(modelData.device);
                                if (page.saveProblem === "")
                                    page.choosingDrive = false;
                            }
                        }
                    }
                    RowLayout {
                        spacing: 10
                        UI.Button {
                            text: qsTr("Look again")
                            onClicked: Installer.refreshDrives()
                        }
                        UI.Button {
                            kind: "text"
                            text: qsTr("Cancel")
                            onClicked: page.choosingDrive = false
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        visible: page.saveProblem !== ""
                        text: page.saveProblem
                        color: UI.Style.danger
                        font.family: UI.Style.fontFamily
                        font.letterSpacing: UI.Style.tracking(12)
                        font.pixelSize: 12
                    }
                }
            }
        }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.min(page.width, 600, infoText.implicitWidth + 40)
            visible: infoText.lines.length > 0
            implicitHeight: infoText.implicitHeight + 32
            radius: UI.Style.radiusMd
            color: UI.Style.surfaceRaised
            border.width: 1
            border.color: UI.Style.borderSubtle

            ColumnLayout {
                id: infoText
                readonly property var lines: {
                    var out = [];
                    if (page.keptOther)
                        out.push(page.keptWindows ? qsTr("When the computer starts you'll see a menu to choose Prism OS or Windows.")
                                                  : qsTr("When the computer starts you'll see a menu to choose Prism OS or your other system."));
                    if (page.keyAdded && Installer.keySaved)
                        out.push(page.wroteDown
                                 ? qsTr("You wrote down your recovery key. Keep it somewhere other than this computer.")
                                 : qsTr("Your recovery key was saved. Keep it somewhere other than this computer."));
                    if (page.keyAsked && !page.keyAdded)
                        out.push(qsTr("The recovery key could not be added, so only your disk password unlocks the disk."));
                    return out;
                }
                anchors.fill: parent
                anchors.margins: 16
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                spacing: 8
                Repeater {
                    model: infoText.lines
                    delegate: Text {
                        required property string modelData
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: modelData
                        color: Qt.rgba(232 / 255, 236 / 255, 248 / 255, 0.85)
                        font.family: UI.Style.fontFamily
                        font.letterSpacing: UI.Style.tracking(13)
                        font.pixelSize: 13
                    }
                }
            }
        }
    }

    }

    WPage {
        visible: page.failed
        anchors.fill: parent
        title: qsTr("The install did not finish")
        subtitle: qsTr("Something went wrong partway through. The details below show where it stopped.")

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 14
            color: Qt.rgba(242 / 255, 160 / 255, 138 / 255, 0.08)
            border.width: 1
            border.color: Qt.rgba(242 / 255, 160 / 255, 138 / 255, 0.30)
            clip: true

            Flickable {
                id: details
                anchors.fill: parent
                anchors.margins: 18
                contentHeight: failure.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: failure
                    width: details.width
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: config.failureMessage
                        wrapMode: Text.WordWrap
                        color: UI.Style.ink
                        font.family: UI.Style.fontFamily
                        font.letterSpacing: UI.Style.tracking(14)
                        font.pixelSize: 14
                        font.weight: UI.Style.weightSemiBold
                    }
                    Text {
                        Layout.fillWidth: true
                        // Calamares marks up the details with HTML, such as the failed command in italics.
                        text: config.failureDetails
                        textFormat: Text.StyledText
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        color: UI.Style.inkStatus
                        font.family: UI.Style.fontFamily
                        font.letterSpacing: UI.Style.tracking(12)
                        font.pixelSize: 12
                    }
                    Text {
                        Layout.fillWidth: true
                        text: qsTr("A full log is saved as installation.log in the live session's Home folder.")
                        wrapMode: Text.WordWrap
                        color: UI.Style.inkMuted
                        font.family: UI.Style.fontFamily
                        font.letterSpacing: UI.Style.tracking(12)
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}
