import QtQuick
import QtCore
import QtQuick.Dialogs
import QtQuick.Layouts
import WildOS.Settings
import WildOS.UI as UI

// Use the same Plasma configuration for timed scenes and fixed photos.
PageScroll {
    id: page
    readonly property bool automatic: !System.slideshow && System.wallpaper === UI.Daylight.automatic

    UI.DaylightClient {
        active: page.automatic && page.visible
    }

    RowLayout {
        Layout.fillWidth: true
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
                text: qsTr("Choose a picture or let your desktop change throughout the day. System colours follow each scene.")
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

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            SectionTitle {
                Layout.fillWidth: true
                text: qsTr("Time of day")
            }
            UI.Toggle {
                accessibleName: qsTr("Change the background with the time of day")
                checked: page.automatic
                onToggled: System.setWallpaper(checked ? UI.Daylight.automatic
                                                       : UI.Daylight.picture(UI.Daylight.current))
            }
        }

        UI.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            color: UI.Style.inkMuted
            text: !page.automatic ? qsTr("Select a scene to keep it all day, or turn on automatic changes.")
                : UI.Daylight.usingWeather ? qsTr("Following local sunrise, sunset and cloud cover. Select a scene to keep it.")
                : qsTr("Dawn at 6 am, sunset at 6 pm and full sun around noon. Select a scene to keep it.")
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: UI.Daylight.scenes
                ColumnLayout {
                    required property int index
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 4
                    WallpaperThumb {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round(width * 9 / 16)
                        source: "file://" + UI.Daylight.picture(index)
                        selected: page.automatic ? UI.Daylight.current === index
                            : !System.slideshow && System.wallpaper === UI.Daylight.picture(index)
                        Accessible.name: modelData.title
                        onClicked: System.setWallpaper(UI.Daylight.picture(index))
                    }
                    UI.Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: modelData.title
                        size: 12
                    }
                }
            }
        }

        UI.Label {
            Layout.fillWidth: true
            visible: page.automatic
            color: UI.Style.inkMuted
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            text: qsTr("Optional city coordinates are rounded to two decimals and sent to Open-Meteo every 30 minutes. Clear them to use the offline clock.")
        }

        RowLayout {
            visible: page.automatic
            Layout.fillWidth: true
            UI.TextField {
                id: city
                Layout.fillWidth: true
                Accessible.name: qsTr("Latitude and longitude")
                placeholderText: qsTr("Latitude, longitude (for example 48.86, 2.35)")
                text: UI.Theme.daylightLocation
                readonly property string pair: UI.Daylight.coordinates(text)
                onAccepted: if (apply.enabled) apply.clicked()
            }
            UI.Button {
                id: apply
                text: qsTr("Apply")
                enabled: city.pair !== "" && city.pair !== UI.Theme.daylightLocation
                onClicked: {
                    UI.Theme.daylightLocation = city.pair;
                    city.text = UI.Theme.daylightLocation;
                }
            }
            UI.Button {
                text: qsTr("Clear")
                enabled: city.text !== "" || UI.Theme.daylightLocation !== ""
                onClicked: {
                    UI.Theme.daylightLocation = "";
                    city.text = "";
                }
            }
        }
        UI.Label {
            Layout.fillWidth: true
            visible: page.automatic && city.text.trim() !== "" && !city.pair
            color: UI.Style.warning
            wrapMode: Text.Wrap
            text: qsTr("Enter a latitude from −90 to 90 and a longitude from −180 to 180, separated by a comma.")
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10

        SectionTitle {
            text: qsTr("Pictures")
        }

        WallpaperGrid {
            current: System.slideshow ? "" : System.wallpaper
            onPicked: path => System.setWallpaper(path)
        }
    }

    FileDialog {
        id: photoDialog
        title: qsTr("Choose a photo")
        nameFilters: [qsTr("Pictures (*.jpg *.jpeg *.png *.webp)")]
        currentFolder: StandardPaths.writableLocation(StandardPaths.PicturesLocation)
        onAccepted: System.setWallpaper(selectedFile.toString())
    }
}
