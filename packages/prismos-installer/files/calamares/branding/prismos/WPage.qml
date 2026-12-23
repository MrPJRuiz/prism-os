/* Page scaffold shared by the installer's QML pages: a title, a line of
 * explanation and the page's own content below. Calamares pads the page area
 * (see stylesheet.qss), so the page starts at its top-left corner. The page
 * itself is transparent: the glass sheet behind it shows through.
 *
 * Some languages need half as much room again as English, so a page that
 * no longer fits scrolls instead of running off the sheet.
 */
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import PrismOS.UI as UI

Item {
    id: page

    property string title: ""
    property string subtitle: ""
    // The space between the page's blocks, which the artboards vary by page.
    property int gap: 22
    // Some artboards start the title a little higher than the usual 36 px.
    property int topInset: 0
    default property alias content: body.data
    // Something small beside the title.
    property alias corner: corner.data

    TextMetrics {
        id: ink
        font: heading.font
        text: page.title
    }

    Flickable {
        id: view
        anchors.fill: parent
        // The page is cut off at its top edge, and the letters of some
        // scripts, Tamil among them, rise above the line they are on.
        anchors.topMargin: Math.max(page.topInset, Math.ceil(-ink.tightBoundingRect.y - heading.baselineOffset))
        anchors.bottomMargin: 22
        contentWidth: width
        contentHeight: column.height
        interactive: contentHeight > height
        clip: interactive
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: UI.ScrollBar {
            policy: view.interactive ? ScrollBar.AlwaysOn : ScrollBar.AsNeeded
        }

        ColumnLayout {
            id: column
            // Leaves the bar a strip of its own beside the cards.
            width: view.width - (view.interactive ? 14 : 0)
            height: Math.max(implicitHeight, view.height)
            spacing: page.gap

            ColumnLayout {
                Layout.fillWidth: true
                visible: page.title !== "" || corner.visible
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16

                    Text {
                        id: heading
                        Layout.fillWidth: true
                        text: page.title
                        color: "#101d40"
                        font.family: "Albert Sans"
                        font.pixelSize: 31
                        font.weight: 650
                        font.letterSpacing: -0.28
                        wrapMode: Text.WordWrap
                    }
                    Row {
                        id: corner
                        Layout.alignment: Qt.AlignTop
                        // The page ends here, and the focus ring is 3 px out.
                        Layout.topMargin: 3
                        Layout.rightMargin: 3
                        visible: children.length > 0
                    }
                }
                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: page.subtitle
                    color: Qt.rgba(0.06, 0.11, 0.25, 0.8)
                    font.family: "Albert Sans"
                    font.pixelSize: 14
                    lineHeightMode: Text.FixedHeight
                    lineHeight: 21
                    wrapMode: Text.WordWrap
                }
            }

            ColumnLayout {
                id: body
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: page.gap
            }
        }
    }
}
