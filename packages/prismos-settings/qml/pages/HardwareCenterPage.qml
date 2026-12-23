import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs as Dialogs
import PrismOS.Settings
import PrismOS.UI as UI

PageScroll {
    id: page
    HardwareTools { id: tools }
    Component.onCompleted: tools.run("center")

    Dialogs.FileDialog {
        id: save
        title: qsTr("Export hardware report")
        fileMode: Dialogs.FileDialog.SaveFile
        nameFilters: [qsTr("JSON report (*.json)")]
        defaultSuffix: "json"
        onAccepted: tools.saveReport(selectedFile)
    }

    UI.Card {
        Layout.fillWidth: true
        clipContent: false
        Column {
            width: parent.width
            UI.SettingRow {
                title: tools.busy ? qsTr("Reading hardware…") : qsTr("Hardware overview")
                description: tools.data.captured ? qsTr("Snapshot taken %1. PCIe speeds can drop while idle.").arg(tools.data.capturedAt ? Format.timestamp(tools.data.capturedAt, true) : tools.data.captured) : qsTr("Only readings reported by this computer are shown.")
                iconName: "chip"
                UI.Button {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Refresh")
                    enabled: !tools.busy
                    onClicked: tools.run("center")
                }
            }
            UI.SettingRow {
                title: qsTr("Share a hardware report")
                description: tools.message || qsTr("Includes models, drivers, sensor readings and drive health. Omits account names, serial numbers and network addresses.")
                UI.Button {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Export…")
                    enabled: !!tools.data.sections && !tools.busy
                    onClicked: save.open()
                }
            }
        }
    }
    Repeater {
        model: tools.data.sections || []
        ColumnLayout {
            id: section
            required property var modelData
            Layout.fillWidth: true
            spacing: 8
            SectionTitle { text: section.modelData.title }
            UI.Card {
                Layout.fillWidth: true
                clipContent: false
                Column {
                    width: parent.width
                    Repeater {
                        model: section.modelData.rows
                        UI.SettingRow {
                            required property var modelData
                            title: modelData.title
                            description: modelData.reportedAt
                                ? qsTr("%1 · Report %2").arg(modelData.description).arg(Format.timestamp(modelData.reportedAt))
                                : modelData.description
                        }
                    }
                }
            }
        }
    }
    SectionTitle { text: qsTr("Hardware settings") }
    Repeater {
        model: ["hardware", "graphicsdriver", "displayadvanced", "powertools", "storagetools", "networktools", "gamingtools"]
        ToolLink {
            required property string modelData
            destination: modelData
        }
    }
}
