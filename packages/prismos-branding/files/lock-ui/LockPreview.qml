import QtQuick
import PrismOS.UI as UI

Item {
    id: preview
    property var options: null
    property string userName
    implicitWidth: 1440
    implicitHeight: 900

    LockClock {
        width: parent.width
        preview: parent.options
    }

    AccountDock {
        visible: !!preview.options
        x: parent.width * (preview.options && preview.options.Position === 1 ? 0.5 : 0.32) - width / 2
        y: preview.options && preview.options.Position === 2 ? parent.height * 0.53 : parent.height - height - 64
        userName: preview.userName
        showAvatar: !!preview.options && preview.options.Avatar
        selectable: true
        Rectangle {
            anchors.fill: parent
            color: "#99050b20"
            radius: height / 2
            UI.Label {
                anchors.left: parent.left
                anchors.leftMargin: 22
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("Password")
                size: 17
                color: "#c6cde4"
            }
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                width: 44
                height: 44
                radius: 22
                color: "#a7f5ff"
                UI.Icon { anchors.centerIn: parent; name: "arrow"; color: "#09132c" }
            }
        }
    }
}
