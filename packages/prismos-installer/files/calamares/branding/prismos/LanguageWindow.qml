/* The list of languages, opened by the button on the first page. It is the
 * USB start-up menu's own list, each language named in itself. Picking one
 * switches the whole installer at once, behind this window too, and decides
 * the language, time zone and suggested keyboard of the installed system
 * (Language in the PrismOS.Installer module).
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import PrismOS.Installer
import PrismOS.UI as UI

Window {
    id: win

    readonly property var shown: {
        var query = search.text.trim().toLowerCase();
        return Language.available.filter(function(l) {
            return query === "" || l.name.toLowerCase().indexOf(query) >= 0 || l.english.toLowerCase().indexOf(query) >= 0;
        });
    }

    function open() {
        x = screen.virtualX + Math.round((screen.width - width) / 2);
        y = screen.virtualY + Math.round((screen.height - height) / 2);
        search.text = "";
        show();
        raise();
        requestActivate();
        search.forceActiveFocus();
        markCurrent();
    }

    function markCurrent() {
        for (var i = 0; i < shown.length; ++i) {
            if (shown[i].code === Language.current.code) {
                list.currentIndex = i;
                return;
            }
        }
        list.currentIndex = -1;
    }
    onShownChanged: Qt.callLater(markCurrent)

    width: 520
    height: 600
    flags: Qt.Dialog | Qt.FramelessWindowHint
    modality: Qt.ApplicationModal
    color: "transparent"
    title: qsTr("Choose your language")

    Shortcut {
        sequences: [StandardKey.Cancel]
        onActivated: win.close()
    }

    Rectangle {
        anchors.fill: parent
        radius: UI.Style.radiusDialog
        color: "#ffffff"
        border.width: 1
        border.color: UI.Style.borderDialog

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 14

            Text {
                Layout.fillWidth: true
                text: win.title
                color: UI.Style.ink
                font.family: UI.Style.fontFamily
                font.letterSpacing: UI.Style.tracking(18)
                font.pixelSize: 18
                font.weight: UI.Style.weightSemiBold
                wrapMode: Text.WordWrap
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: search.implicitHeight

                UI.TextField {
                    id: search
                    anchors.left: parent.left
                    anchors.right: parent.right
                    size: "large"
                    leftPadding: 40
                    placeholderText: qsTr("Search languages")
                    Accessible.name: qsTr("Search languages")
                    // Enter takes the only one left, or the one picked.
                    onAccepted: {
                        if (win.shown.length === 1)
                            Language.pick(win.shown[0].code);
                        win.close();
                    }
                    Keys.onDownPressed: list.view.forceActiveFocus()
                }
                WIcon {
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    stroke: UI.Style.inkMuted
                    strokeWidth: 2
                    path: "M18 11a7 7 0 1 1-14 0a7 7 0 1 1 14 0 M16 16l4.5 4.5"
                }
            }

            WList {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                model: win.shown
                textRole: "name"
                detailRole: "english"
                onPicked: function(index) {
                    if (index >= 0 && index < win.shown.length)
                        Language.pick(win.shown[index].code);
                }

                Text {
                    anchors.centerIn: parent
                    width: parent.width - 48
                    visible: win.shown.length === 0
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("No language matches \"%1\"").arg(search.text)
                    color: UI.Style.inkMuted
                    font.family: UI.Style.fontFamily
                    font.letterSpacing: UI.Style.tracking(13)
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                }
            }

            WButton {
                Layout.alignment: Qt.AlignRight
                primary: true
                text: qsTr("Done")
                onClicked: win.close()
            }
        }
    }
}
