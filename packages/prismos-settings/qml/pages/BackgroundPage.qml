import QtQuick
import QtCore
import QtQuick.Dialogs
import QtQuick.Layouts
import PrismOS.Settings
import PrismOS.UI as UI

// Background: every installed wallpaper, or a photo of your own. Changes
// apply straight away. With a different wallpaper in dark mode, the two
// cards at the top say which one the pictures below are for.
PageScroll {
    id: page

    property bool forLight: System.lightMode

    function choose(path) {
        if (System.modeWallpapers) {
            System.setModeWallpaper(forLight, path);
        } else {
            System.setWallpaper(path);
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: !System.modeWallpapers
        spacing: 20

        Preview {
            Layout.preferredWidth: 320
            Layout.preferredHeight: 190
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 8

            UI.Label {
                Layout.fillWidth: true
                text: qsTr("Your background")
                size: 15
                font.weight: UI.Style.weightSemiBold
            }

            UI.Label {
                Layout.fillWidth: true
                text: qsTr("Pictures look best when they are darker at the bottom, so the taskbar sits comfortably.")
                color: UI.Style.inkMuted
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }

            UI.Button {
                Layout.topMargin: 6
                text: qsTr("Choose a photo")
                iconName: "image"
                onClicked: photoDialog.open()
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: System.modeWallpapers
        spacing: 12

        Repeater {
            model: [
                { light: true, name: qsTr("Light mode"), wallpaper: System.lightWallpaper },
                { light: false, name: qsTr("Dark mode"), wallpaper: System.darkWallpaper }
            ]

            UI.ChoiceCard {
                id: modeCard
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.maximumWidth: 360
                title: modelData.name
                showIndicator: true
                checkable: false
                checked: page.forLight === modelData.light
                onClicked: page.forLight = modelData.light

                DesktopPreview {
                    Layout.fillWidth: true
                    Layout.preferredHeight: width * 0.5
                    wallpaper: modeCard.modelData.wallpaper
                    sketch: false
                    Accessible.ignored: true
                }
            }
        }
    }

    UI.Card {
        Layout.fillWidth: true

        UI.SettingRow {
            width: parent.width
            title: qsTr("Use a different wallpaper in dark mode")
            description: System.modeWallpapers && System.slideshow ? qsTr("Waits while your wallpaper changes automatically")
                : qsTr("Your wallpaper changes when the theme goes from light to dark and back")
            status: System.modeWallpapers ? qsTr("On") : qsTr("Off")

            UI.Toggle {
                anchors.verticalCenter: parent.verticalCenter
                checked: System.modeWallpapers
                Accessible.name: qsTr("Use a different wallpaper in dark mode")
                onToggled: {
                    System.setModeWallpapers(checked);
                    page.forLight = Qt.binding(() => System.lightMode);
                }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10

        RowLayout {
            Layout.fillWidth: true

            SectionTitle {
                Layout.fillWidth: true
                text: qsTr("Pictures")
            }

            UI.Button {
                visible: System.modeWallpapers
                text: qsTr("Choose a photo")
                iconName: "image"
                onClicked: photoDialog.open()
            }
        }

        WallpaperGrid {
            current: !System.modeWallpapers ? System.wallpaper : page.forLight ? System.lightWallpaper : System.darkWallpaper
            onPicked: path => page.choose(path)
        }
    }

    FileDialog {
        id: photoDialog
        title: qsTr("Choose a photo")
        nameFilters: [qsTr("Pictures (*.jpg *.jpeg *.png *.webp)")]
        currentFolder: StandardPaths.writableLocation(StandardPaths.PicturesLocation)
        onAccepted: page.choose(selectedFile.toString())
    }
}
