import QtQuick
import PrismOS.Settings
import PrismOS.UI as UI

Flow {
    id: picker

    property string selected: ""
    property int diameter: 72
    signal chosen(string picture)
    spacing: 8

    Repeater {
        model: Users.setupPictures

        delegate: Rectangle {
            required property string modelData
            width: picker.diameter
            height: width
            radius: width / 2
            color: "transparent"
            border.width: picker.selected === modelData ? 3 : activeFocus || pointer.containsMouse ? 2 : 0
            border.color: UI.Style.accentText
            activeFocusOnTab: true
            enabled: Users.busy === ""
            Accessible.role: Accessible.Button
            Accessible.checked: picker.selected === modelData
            Accessible.name: qsTr("Choose %1").arg(modelData.split("/").pop().replace(".png", "").replace("avatar-default", qsTr("Default")))
            Accessible.onPressAction: picker.chosen(modelData)
            Keys.onReturnPressed: picker.chosen(modelData)
            Keys.onSpacePressed: picker.chosen(modelData)

            UI.Avatar {
                anchors.centerIn: parent
                size: picker.diameter - 10
                source: parent.modelData
            }

            MouseArea {
                id: pointer
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: picker.chosen(parent.modelData)
            }
        }
    }
}
