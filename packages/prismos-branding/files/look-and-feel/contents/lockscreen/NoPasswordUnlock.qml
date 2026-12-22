import QtQuick
import PrismOS.UI as UI

import "file:///usr/share/prismos/lock-ui" as LockUI
import "components"

// Shown when authentication succeeded without a password prompt, for example
// with a fingerprint or for an account with no password: one clear button.
FocusScope {
    id: screen

    property Item backdrop: null
    property real screenHeight: height
    property int position: 0
    property bool showAvatar: true
    property string userName: ""
    property string userImage: ""

    focus: true

    Column {
        width: Math.min(506, parent.width - 32)
        x: Math.max(16, Math.round(parent.width * (screen.position === 1 ? 0.5 : 0.32) - width / 2))
        y: Math.max(12, Math.min(screen.screenHeight - implicitHeight - (parent.width < 1140 ? 92 : 24),
            screen.position === 2 ? screen.screenHeight * 0.53 : screen.screenHeight - dock.height - 64))
        spacing: 14

        LockUI.AccountDock {
            id: dock
            width: parent.width
            userName: screen.userName
            picture: screen.userImage
            showAvatar: screen.showAvatar

            UI.Button {
                id: unlockButton

                anchors.fill: parent
                kind: "primary"
                size: "large"
                focus: true
                text: qsTr("Unlock")

                onClicked: Qt.quit()
                Keys.onReturnPressed: clicked()
                Keys.onEnterPressed: clicked()
            }
        }
    }

    Component.onCompleted: unlockButton.forceActiveFocus()
}
