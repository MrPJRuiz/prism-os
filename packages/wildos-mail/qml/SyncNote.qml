import QtQuick
import QtQuick.Layouts
import WildOS.Mail
import WildOS.UI as UI

// The card at the bottom of Mail's, People's and Tasks' left column: where
// the contacts or tasks are kept, or when the mail was last checked.
Rectangle {
    id: note

    property string iconName: "shield-check"
    property color iconColor: UI.Style.success
    property string title
    property string detail
    property color titleColor: UI.Style.ink
    property bool strong: true
    readonly property bool hovered: noteMouse.containsMouse

    signal clicked()

    implicitHeight: content.implicitHeight + 22
    radius: UI.Style.radiusPanel
    color: noteMouse.containsMouse ? Qt.tint(MailStyle.pane, MailStyle.paneHover) : MailStyle.pane
    border.width: 1
    border.color: UI.Style.borderSubtle

    MouseArea {
        id: noteMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: note.clicked()
    }

    RowLayout {
        id: content
        anchors.fill: parent
        anchors.margins: 11
        anchors.leftMargin: 12
        spacing: 10

        MailIcon {
            name: note.iconName
            size: 18
            color: note.iconColor
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            UI.Label {
                Layout.fillWidth: true
                text: note.title
                size: 12
                color: note.titleColor
                font.weight: note.strong ? UI.Style.weightSemiBold : UI.Style.weightRegular
                elide: Text.ElideRight
            }
            UI.Label {
                Layout.fillWidth: true
                visible: note.detail.length > 0
                text: note.detail
                size: 11
                color: UI.Style.inkMuted
                elide: Text.ElideRight
            }
        }
    }
}
