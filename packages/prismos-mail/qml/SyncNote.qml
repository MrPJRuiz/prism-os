import QtQuick
import QtQuick.Layouts
import PrismOS.Mail
import PrismOS.UI as UI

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
    // A card with nothing to do on a click (Mail offline with no way to
    // check) shows no hover and no hand.
    property bool clickable: true
    // What a click does, shown on hover. It takes over from the labels' own
    // tooltip for text cut short, so only one tooltip shows, with the whole
    // title on top when it doesn't fit.
    property string tip
    readonly property bool hovered: clickable && hover.hovered

    signal clicked()

    implicitHeight: content.implicitHeight + 22
    radius: UI.Style.radiusPanel
    color: hovered ? Qt.tint(MailStyle.pane, MailStyle.paneHover) : MailStyle.pane
    border.width: 1
    border.color: UI.Style.borderSubtle

    // The hover is the card's own, not a MouseArea's under the content: a
    // label cut short puts its own hover handler over its text, which took
    // the hover from a MouseArea beneath it, so the card lost its hover
    // over the words.
    HoverHandler {
        id: hover
        cursorShape: note.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
    MouseArea {
        anchors.fill: parent
        enabled: note.clickable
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
                id: titleLabel
                Layout.fillWidth: true
                tipWhenTruncated: note.tip.length === 0
                text: note.title
                size: 12
                color: note.titleColor
                font.weight: note.strong ? UI.Style.weightSemiBold : UI.Style.weightRegular
                elide: Text.ElideRight
            }
            UI.Label {
                Layout.fillWidth: true
                visible: note.detail.length > 0
                tipWhenTruncated: note.tip.length === 0
                text: note.detail
                size: 11
                color: UI.Style.inkMuted
                elide: Text.ElideRight
            }
        }
    }

    UI.Tooltip {
        visible: note.hovered && note.tip.length > 0
        text: titleLabel.truncated ? note.title + "\n" + note.tip : note.tip
    }
}
