import QtQuick
import QtQuick.Layouts
import WildOS.Welcome
import WildOS.UI as UI

StepPage {
    id: page

    signal next()
    signal back()

    // The last step (no step 7 on this PC): Continue reads Finish.
    property bool last: false
    // Step 7's checks are still running, so whether there is one isn't
    // known yet.
    property bool waiting: false
    readonly property bool finishing: FirstBoot.state === "finishing" || FirstBoot.state === "signing-in"

    title: qsTr("Your privacy")
    subtitle: qsTr("Here is everything that could leave this computer, in plain English. Change any of it later in Settings.")
    note: Privacy.error
    noteColor: UI.Style.warning
    Component.onCompleted: focusQuietly(continueButton)

    UI.Card {
        Layout.fillWidth: true
        tinted: true

        Item {
            width: parent.width
            implicitHeight: Math.max(68, bannerText.implicitHeight + 24)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 19
                anchors.rightMargin: 19
                spacing: 14

                UI.Icon {
                    name: "shield-check"
                    size: 22
                    strokeWidth: 2
                    color: UI.Style.accent
                }

                ColumnLayout {
                    id: bannerText
                    Layout.fillWidth: true
                    spacing: 2

                    UI.Label {
                        Layout.fillWidth: true
                        text: qsTr("No account, no advertising ID, no tracking")
                        size: 14
                        font.weight: UI.Style.weightSemiBold
                    }

                    UI.Label {
                        Layout.fillWidth: true
                        text: qsTr("Choose which online features to use.")
                        size: 12
                        color: UI.Style.inkMuted
                    }
                }
            }
        }
    }

    UI.Card {
        Layout.fillWidth: true

        Column {
            width: parent.width

            UI.SettingRow {
                title: qsTr("Check for security updates")
                description: qsTr("Checks for fixes once a day. Nothing about you is sent.")

                UI.Toggle {
                    text: checked ? qsTr("On") : qsTr("Off")
                    checked: Privacy.updateChecks
                    locked: !Privacy.updateChecksAvailable || Privacy.busy
                    lockedReason: Privacy.busy ? qsTr("Saving your last change") : qsTr("The update checker isn't installed on this computer.")
                    Accessible.name: qsTr("Check for security updates")
                    onToggled: Privacy.setUpdateChecks(checked)
                }
            }

            UI.SettingRow {
                title: qsTr("Send crash reports")
                description: qsTr("Automatically send supported KDE crash reports. Diagnostics may include file paths and system details.")

                UI.Toggle {
                    text: checked ? qsTr("On") : qsTr("Off")
                    checked: Privacy.crashReports
                    locked: !Privacy.crashReportsAvailable
                    lockedReason: qsTr("The crash reporter isn't installed on this computer.")
                    Accessible.name: qsTr("Send crash reports")
                    onToggled: Privacy.setCrashReports(checked)
                }
            }

            UI.SettingRow {
                title: qsTr("Location for apps")
                description: qsTr("Review app permissions in Settings under Privacy and security.")
                status: Privacy.location ? qsTr("Service installed") : qsTr("Unavailable")
            }

            UI.SettingRow {
                title: qsTr("Local weather for wallpaper")
                description: qsTr("ipwho.is estimates your area from your IP address. Open-Meteo receives rounded coordinates for the Prism City wallpaper.")
                UI.Toggle {
                    text: checked ? qsTr("On") : qsTr("Off")
                    Accessible.name: qsTr("Local weather for wallpaper")
                    checked: Privacy.localWeather
                    onToggled: Privacy.setLocalWeather(checked)
                }
            }

            UI.SettingRow {
                title: qsTr("Search the web from Start")
                description: qsTr("Send your search to DuckDuckGo only when you choose Search web.")
                UI.Toggle {
                    text: checked ? qsTr("On") : qsTr("Off")
                    Accessible.name: qsTr("Search the web from Start")
                    checked: Privacy.webSearch
                    onToggled: Privacy.setWebSearch(checked)
                }
            }
        }
    }

    buttons: [
        UI.Button {
            text: qsTr("Back")
            onClicked: page.back()
        },
        UI.Button {
            id: continueButton
            text: page.last ? qsTr("Finish") : qsTr("Continue")
            kind: "primary"
            busy: page.waiting || page.finishing
            enabled: !page.waiting && !page.finishing
            onClicked: page.next()
        }
    ]
}
