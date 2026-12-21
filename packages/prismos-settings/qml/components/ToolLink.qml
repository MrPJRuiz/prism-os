import QtQuick
import QtQuick.Layouts
import PrismOS.Settings
import PrismOS.UI as UI

UI.Card {
    id: card
    required property string destination
    readonly property var info: Pages.page(destination)
    visible: Pages.exists(destination)
    Layout.fillWidth: true
    clipContent: false
    UI.SettingRow {
        width: parent.width
        title: card.info.title
        description: card.info.description || ""
        iconName: card.info.icon
        chevron: true
        onClicked: Navigator.open(card.destination)
    }
}
