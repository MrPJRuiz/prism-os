import QtQuick
import QtQuick.Layouts
import PrismOS.Settings
import PrismOS.UI as UI

// Presentation preferences are separate from authentication and lock timing.
PageScroll {
    id: page

    property int revision: 0
    readonly property var switches: [
        { key: "Clock", icon: "clock", title: qsTr("Clock") },
        { key: "Date", icon: "calendar", title: qsTr("Day and date") },
        { key: "Logo", icon: "desktop", title: qsTr("Prism OS logo") },
        { key: "Avatar", icon: "account", title: qsTr("Account picture") },
        { key: "Notifications", icon: "bell", title: qsTr("Notifications") },
        { key: "Media", icon: "music", title: qsTr("Media controls") },
        { key: "Weather", icon: "cloud", title: qsTr("Weather"),
          detail: qsTr("Uses GPS when available or IPinfo’s approximate network location. Open-Meteo updates every 15 minutes. Hidden offline.") },
        { key: "City", icon: "location", title: qsTr("Show city name") }
    ]
    readonly property var options: {
        const result = {};
        if (revision >= 0) {
            for (const row of switches)
                result[row.key] = System.config("prismosrc", "LockScreen", row.key, true);
            for (const key of ["Position", "Unit"])
                result[key] = System.config("prismosrc", "LockScreen", key, key === "Unit" ? 2 : 0);
        }
        return result;
    }

    function save(key, value) {
        System.setConfig("prismosrc", "LockScreen", key, value);
        revision++;
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 20

        Preview {
            Layout.preferredWidth: 320
            Layout.preferredHeight: 190
            wallpaper: System.lockWallpaper
            lockScreen: true
            lockOptions: page.options
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 8

            UI.Label {
                Layout.fillWidth: true
                text: qsTr("Lock screen preview")
                size: 15
                font.weight: UI.Style.weightSemiBold
            }

            UI.Label {
                Layout.fillWidth: true
                text: qsTr("Changes appear the next time you lock. The sign-in screen uses your layout after you sign out.")
                color: UI.Style.inkMuted
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }

            UI.Button {
                Layout.topMargin: 6
                visible: System.lockWallpaper !== System.wallpaper
                text: qsTr("Use my desktop background")
                onClicked: System.setLockWallpaper(System.wallpaper)
            }
        }
    }

    SectionTitle { text: qsTr("Layout and information") }

    UI.Card {
        Layout.fillWidth: true
        Column {
            width: parent.width
            UI.SettingRow {
                iconName: "lock"
                title: qsTr("Sign-in position")
                UI.ComboBox {
                    anchors.verticalCenter: parent.verticalCenter
                    model: [qsTr("Bottom left"), qsTr("Bottom centre"), qsTr("Middle left")].map((text, value) => ({ text, value }))
                    currentIndex: page.options.Position
                    onActivated: index => page.save("Position", index)
                }
            }

            Repeater {
                model: page.switches
                delegate: UI.SettingRow {
                    id: row
                    required property var modelData
                    iconName: modelData.icon
                    title: modelData.title
                    description: modelData.detail || ""
                    enabled: modelData.key !== "City" || page.options.Weather
                    UI.Toggle {
                        anchors.verticalCenter: parent.verticalCenter
                        checked: page.options[row.modelData.key]
                        Accessible.name: row.title
                        onToggled: page.save(row.modelData.key, checked)
                    }
                }
            }

            UI.SettingRow {
                iconName: "cloud"
                title: qsTr("Temperature unit")
                enabled: page.options.Weather
                UI.ComboBox {
                    anchors.verticalCenter: parent.verticalCenter
                    model: [qsTr("Regional default"), qsTr("Celsius"), qsTr("Fahrenheit")].map((text, value) => ({ text, value }))
                    currentIndex: page.options.Unit
                    onActivated: index => page.save("Unit", index)
                }
            }
        }
    }

    UI.Button {
        text: qsTr("Reset layout")
        onClicked: {
            for (const row of page.switches)
                System.setConfig("prismosrc", "LockScreen", row.key, true);
            System.setConfig("prismosrc", "LockScreen", "Unit", 2);
            page.save("Position", 0);
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10

        SectionTitle {
            text: qsTr("Pictures")
        }

        WallpaperGrid {
            current: System.lockWallpaper
            onPicked: path => System.setLockWallpaper(path)
        }
    }

    UI.Card {
        Layout.fillWidth: true

        Column {
            width: parent.width

            UI.SettingRow {
                iconName: "lock"
                title: qsTr("Screen lock")
                description: qsTr("When the screen locks and asks for your password")
                chevron: true
                onClicked: Navigator.open("screenlock")
            }
        }
    }
}
