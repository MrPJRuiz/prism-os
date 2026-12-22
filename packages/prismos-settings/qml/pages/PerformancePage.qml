import QtQuick
import QtQuick.Layouts
import PrismOS.Settings
import PrismOS.UI as UI

PageScroll {
    id: page
    Component.onCompleted: System.refreshPower()
    readonly property var profiles: [
        { value: "power-saver", text: qsTr("Efficiency"), detail: qsTr("Conserve energy and skip app preloading.") },
        { value: "balanced", text: qsTr("Balanced"), detail: qsTr("Adjust CPU speed to demand and preload common apps when memory allows.") },
        { value: "performance", text: qsTr("Performance"), detail: qsTr("Favor CPU responsiveness and preload more app resources. Uses more power.") }
    ]
    readonly property var modes: profiles.filter(p => System.powerProfiles.includes(p.value))
    readonly property int selected: modes.findIndex(p => p.value === System.powerProfile)

    UI.Card {
        Layout.fillWidth: true
        Column {
            width: parent.width
            UI.SettingRow {
                title: qsTr("Performance profile")
                description: page.selected >= 0 ? page.modes[page.selected].detail : qsTr("Profiles depend on power management support on this PC.")
                UI.ComboBox {
                    anchors.verticalCenter: parent.verticalCenter
                    Accessible.name: qsTr("Performance profile")
                    model: page.modes
                    enabled: page.modes.length > 0
                    currentIndex: page.selected
                    onActivated: index => System.setPowerProfile(model[index].value)
                }
            }
            UI.SettingRow {
                title: qsTr("Desktop animations")
                description: qsTr("Choose how fast windows and menus move. Instant disables motion.")
                UI.ComboBox {
                    anchors.verticalCenter: parent.verticalCenter
                    Accessible.name: qsTr("Desktop animations")
                    model: [{value: 0, text: qsTr("Instant")}, {value: 0.35, text: qsTr("Very fast")},
                            {value: 0.5, text: qsTr("Fast")}, {value: 0.75, text: qsTr("Standard")}, {value: 1, text: qsTr("Relaxed")}]
                    currentIndex: model.findIndex(p => Math.abs(p.value - UI.Style.animationFactor) < 0.001)
                    onActivated: index => {
                        System.setConfig("kdeglobals", "KDE", "AnimationDurationFactor", model[index].value)
                        System.reloadKWin()
                    }
                }
            }
        }
    }
    ToolLink { destination: "powertools" }
    ToolLink { destination: "power" }
}
