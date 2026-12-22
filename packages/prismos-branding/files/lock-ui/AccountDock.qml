import QtQuick
import QtQuick.Templates as T
import PrismOS.UI as UI

Rectangle {
    id: dock
    property string userName
    property url picture
    property bool showAvatar: true
    property bool selectable: false
    property var choices: []
    default property alias controls: slot.data

    implicitWidth: 506
    implicitHeight: 86
    radius: height / 2
    color: "#db101939"
    border.color: "#60c2dfff"

    T.AbstractButton {
        id: account
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        height: 62
        width: Math.min(192, dock.width * 0.32)
        hoverEnabled: true
        enabled: dock.selectable
        focusPolicy: Qt.StrongFocus
        Accessible.name: qsTr("Switch user") + ", " + dock.userName
        background: Rectangle {
            radius: height / 2
            color: account.hovered || menu.opened ? "#22ffffff" : "transparent"
            UI.FocusRing { visible: account.visualFocus; targetRadius: parent.radius }
        }
        contentItem: Item {
            UI.Avatar {
                id: avatar
                anchors.left: parent.left
                anchors.leftMargin: 5
                anchors.verticalCenter: parent.verticalCenter
                visible: dock.showAvatar && dock.width >= 420
                // The circular photo mask needs shaders. Use the built-in
                // silhouette on the software renderer instead of an empty ring.
                readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software
                source: software ? "" : dock.picture
                defaultPicture: software ? "" : "file:///usr/share/prismos/avatar-default.png"
                size: 54
                ring: true
            }
            UI.Label {
                anchors.left: avatar.visible ? avatar.right : parent.left
                anchors.leftMargin: 12
                anchors.right: arrow.visible ? arrow.left : parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                text: dock.userName
                textFormat: Text.PlainText
                elide: Text.ElideRight
                size: 20
                color: "white"
                font.weight: UI.Style.weightSemiBold
            }
            UI.Icon {
                id: arrow
                visible: dock.selectable
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                name: "chevron-down"
                color: "white"
                rotation: menu.opened ? 180 : 0
            }
        }
        onClicked: {
            if (!dock.choices.length)
                return;
            menu.entries = dock.choices;
            menu.popup(account, 0, -menu.implicitHeight - 6);
        }
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
        UI.Menu { id: menu; minimumWidth: 240 }
    }

    Item {
        id: slot
        anchors.left: account.right
        anchors.leftMargin: 10
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        height: 60
    }
}
