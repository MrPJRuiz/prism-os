import QtQuick
import QtQuick.Layouts
import PrismOS.UI as UI

Rectangle {
    id: guide
    required property string code
    implicitHeight: guideContent.implicitHeight + 32
    radius: UI.Style.radiusMd
    color: UI.Style.accentTint
    border.color: UI.Style.accentBorder

    ColumnLayout {
        id: guideContent
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10

        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("Secure Boot · Write down this one-time code")
            wrapMode: Text.WordWrap
            color: UI.Style.ink
            font.family: UI.Style.fontFamily
            font.pixelSize: 18
            font.weight: UI.Style.weightSemiBold
        }
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.min(guide.width - 36, 288)
            implicitHeight: 52
            radius: 10
            color: "#102348"
            Text {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: guide.code
                textFormat: Text.PlainText
                font.family: "monospace"
                font.pixelSize: 32
                font.letterSpacing: 5
                font.bold: true
                fontSizeMode: Text.HorizontalFit
                color: "#ffffff"
            }
        }
        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("After restart, enroll the Prism OS key so Secure Boot can verify it.")
            color: UI.Style.inkStatus
            font.family: UI.Style.fontFamily
            font.pixelSize: 14
            wrapMode: Text.WordWrap
        }
        Repeater {
            model: [
                qsTr("Choose Restart now. When the blue screen appears, press any key within 30 seconds."),
                qsTr("Use the arrow keys and Enter to select Enroll MOK → Continue → Yes."),
                qsTr("At the password prompt, type the 8 digits above and press Enter. The digits may stay hidden."),
                qsTr("Select Reboot to continue setup.")
            ]
            delegate: RowLayout {
                required property int index
                required property string modelData
                Layout.fillWidth: true
                spacing: 12
                Rectangle {
                    Layout.alignment: Qt.AlignTop
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 13
                    color: "#bceaff"
                    Text {
                        anchors.centerIn: parent
                        text: index + 1
                        font.family: UI.Style.fontFamily
                        font.weight: UI.Style.weightSemiBold
                        font.pixelSize: 15
                        color: "#102348"
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: modelData
                    wrapMode: Text.WordWrap
                    color: UI.Style.ink
                    font.family: UI.Style.fontFamily
                    font.pixelSize: 15
                }
            }
        }
    }
}
