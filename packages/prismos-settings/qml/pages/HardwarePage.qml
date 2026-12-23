import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs as Dialogs
import PrismOS.Settings
import PrismOS.UI as UI

PageScroll {
    id: page
    required property string area
    readonly property bool gaming: area === "gaming"
    readonly property bool desktop: area === "desktop"
    readonly property bool power: area === "power"
    readonly property bool storage: area === "storage"
    readonly property bool network: area === "network"
    readonly property bool steam: Compat32.steamDeb || Compat32.steamInstalled || WindowsGames.steamInstalled
    HardwareTools { id: tools }
    HardwareTools { id: library }
    readonly property var titles: library.data.games || []
    readonly property var matches: titles.filter(g => (g.title + " " + g.source).toLowerCase().includes(search.text.trim().toLowerCase()))
    readonly property var picked: matches[games.currentIndex]
    readonly property var runs: library.data.runs || []
    function refresh() {
        if (gaming) {
            library.run("steam", "library");
            Compat32.refresh();
            WindowsGames.refresh();
            Displays.reload();
        }
        if (!desktop)
            tools.run(area);
    }
    Component.onCompleted: refresh()

    component ActionCard: UI.Card {
        id: actionCard
        required property string heading
        required property string detail
        required property string button
        signal requested()
        Layout.fillWidth: true
        clipContent: false
        Column {
            width: parent.width
            UI.SettingRow {
                title: actionCard.heading
                description: actionCard.detail
                UI.Button {
                    anchors.verticalCenter: parent.verticalCenter
                    text: actionCard.button
                    enabled: !tools.busy
                    onClicked: actionCard.requested()
                }
            }
        }
    }

    component ModuleCard: ActionCard {
        required property string plugin
        property bool supported: true
        visible: supported && KcmHost.available(plugin)
        button: qsTr("Open")
        onRequested: KcmHost.openWindow(plugin, heading)
    }

    ActionCard {
        visible: !page.desktop
        heading: page.gaming ? qsTr("Gaming readiness") : page.network ? qsTr("Network adapters")
            : page.storage ? qsTr("Drive reports") : qsTr("Temperature, fans and power")
        detail: tools.busy ? qsTr("Working…") : page.storage ? qsTr("Latest reports from the system disk service")
            : page.network ? qsTr("Link speed measures the local connection. Use the download test to check internet throughput.")
            : page.power ? qsTr("Refresh for current readings. Only sensors exposed by your hardware are listed.")
            : qsTr("Check the installed tools and connected displays")
        button: qsTr("Refresh")
        onRequested: page.refresh()
    }

    UI.Card {
        Layout.fillWidth: true
        clipContent: false
        visible: !!tools.message
        UI.SettingRow {
            width: parent.width
            title: qsTr("Result")
            description: tools.message
        }
    }

    UI.Card {
        Layout.fillWidth: true
        clipContent: false
        visible: page.gaming
        Column {
            width: parent.width
            UI.SettingRow {
                title: qsTr("Steam and Proton")
                description: (page.steam ? qsTr("Steam detected") : qsTr("Steam not detected"))
                    + " · " + (WindowsGames.installed ? qsTr("Prism Proton %1").arg(WindowsGames.installed) : qsTr("Prism Proton not detected"))
                    + " · " + (Compat32.active ? qsTr("32-bit active") : qsTr("32-bit inactive"))
                chevron: true
                onClicked: Navigator.open("steamgames")
            }
            Repeater {
                model: page.gaming ? Displays.outputs.filter(o => o.enabled) : []
                UI.SettingRow {
                    required property var modelData
                    title: modelData.name + " · " + modelData.signal
                    description: [modelData.hdr ? qsTr("HDR on") : modelData.hdrCapable ? qsTr("HDR off") : qsTr("HDR unavailable"),
                        !modelData.vrrCapable ? qsTr("Adaptive sync unavailable") : [qsTr("Adaptive sync off"), qsTr("Adaptive sync always"), qsTr("Adaptive sync automatic")][modelData.vrrMode]].join(" · ")
                    chevron: true
                    onClicked: {
                        Displays.selectedId = modelData.id;
                        Navigator.open("displayadvanced");
                    }
                }
            }
            UI.SettingRow {
                visible: page.gaming && page.steam && tools.data.mango !== undefined && !tools.busy
                title: qsTr("Optional gaming tools")
                description: [
                    Compat32.gameModeInstalled ? qsTr("GameMode installed") : qsTr("GameMode not detected"),
                    Compat32.gamescope ? qsTr("Gamescope installed") : qsTr("Gamescope not detected"),
                    tools.data.mango ? qsTr("MangoHud detected on this PC") : qsTr("No system MangoHud detected")
                ].join(" · ")
                chevron: true
                onClicked: Navigator.open("steamgames")
            }
        }
    }

    SectionTitle { visible: page.gaming; text: qsTr("Game library") }
    UI.Card {
        Layout.fillWidth: true
        visible: page.gaming
        clipContent: false
        Column {
            width: parent.width
            UI.SettingRow {
                title: library.busy ? qsTr("Looking for games…") : page.titles.length === 1 ? qsTr("1 game found") : qsTr("%1 games found").arg(page.titles.length)
                description: library.message || (page.titles.length ? qsTr("Local Steam, Heroic and Lutris libraries. Choose a game to see its details.")
                    : qsTr("Install a game in Steam, Heroic or Lutris, then refresh. External libraries need to be mounted."))
                UI.SearchField {
                    id: search
                    visible: page.titles.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: 210
                    accessibleName: qsTr("Find a game or launcher")
                    placeholderText: accessibleName
                    onTextChanged: games.currentIndex = 0
                }
            }
            ListView {
                id: games
                visible: count > 0
                width: parent.width
                height: visible ? 146 : 0
                leftMargin: 14
                rightMargin: 14
                orientation: ListView.Horizontal
                clip: true
                spacing: 10
                model: page.matches
                keyNavigationEnabled: true
                delegate: UI.Button {
                    id: tile
                    required property var modelData
                    required property int index
                    width: 182
                    height: 134
                    kind: games.currentIndex === index ? "primary" : "secondary"
                    Accessible.name: modelData.title + " · " + modelData.source
                    Accessible.selected: games.currentIndex === index
                    onClicked: games.currentIndex = index
                    contentItem: Column {
                        spacing: 3
                        Rectangle {
                            width: parent.width
                            height: 68
                            color: UI.Style.surfaceTile
                            radius: 6
                            UI.Label {
                                anchors.centerIn: parent
                                visible: art.status !== Image.Ready
                                text: tile.modelData.title.slice(0, 1).toUpperCase()
                                size: 28
                            }
                            Image {
                                id: art
                                anchors.fill: parent
                                source: tile.modelData.art
                                asynchronous: true
                                sourceSize.width: 340
                                fillMode: Image.PreserveAspectCrop
                                clip: true
                            }
                        }
                        UI.Label { width: parent.width; text: tile.modelData.title; color: tile.textColor; font.weight: UI.Style.weightSemiBold }
                        UI.Label { width: parent.width; text: tile.modelData.source; color: tile.primary ? tile.textColor : UI.Style.inkMuted; size: 12 }
                    }
                }
            }
            UI.SettingRow {
                visible: page.titles.length > 0
                title: page.picked ? page.picked.title : qsTr("No matching games")
                description: page.picked ? [page.picked.source, page.picked.app ? qsTr("App %1").arg(page.picked.app) : page.picked.detail].filter(Boolean).join(" · ") : qsTr("Try a different name or launcher.")
                UI.Button {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: page.steam && !!page.picked && !!page.picked.app
                    enabled: !profile.locked && !library.busy
                    text: qsTr("Play in Steam")
                    onClicked: Qt.openUrlExternally("steam://rungameid/" + page.picked.app)
                }
                UI.Button {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: page.steam && !!page.picked && !!page.picked.app
                    enabled: !profile.locked
                    text: qsTr("Choose for preset")
                    onClicked: {
                        profile.selectApp(page.picked.app, page.picked.source.includes("Flatpak"));
                        page.contentY = Math.max(0, Math.min(page.contentHeight - page.height, profile.y - 12));
                    }
                }
            }
            UI.SettingRow {
                visible: !!page.picked && !!page.picked.app
                title: qsTr("Game compatibility")
                description: page.picked && page.picked.detail ? qsTr("Steam tool override: %1").arg(page.picked.detail)
                    : qsTr("No per-game tool override detected. Check player reports before choosing Proton.")
                UI.LinkButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("View on ProtonDB")
                    onClicked: Qt.openUrlExternally("https://www.protondb.com/app/" + page.picked.app)
                }
            }
        }
    }
    SectionTitle { visible: page.gaming; text: qsTr("Performance history") }
    UI.Card {
        visible: page.gaming
        Layout.fillWidth: true
        clipContent: false
        Column {
            width: parent.width
            UI.SettingRow {
                title: page.runs.length ? qsTr("Recent recordings") : qsTr("No recordings yet")
                description: page.runs.length ? qsTr("Average FPS and sampled frame times. Lower 99th percentile times mean fewer long frames.")
                    : qsTr("For native Steam with MangoHud, select a game, enable Record performance, apply the preset and play. Refresh here after exiting.")
                UI.Button {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !!library.data.folder
                    text: qsTr("Open logs")
                    onClicked: Qt.openUrlExternally(library.data.folder)
                }
            }
            Repeater {
                model: page.runs
                UI.SettingRow {
                    required property var modelData
                    title: modelData.title + " · " + (modelData.recordedAt ? Format.timestamp(modelData.recordedAt) : modelData.stamp)
                    status: modelData.fps + " FPS"
                    description: qsTr("%1 ms average · %2 ms at the 99th percentile · %3 samples").arg(modelData.ms).arg(modelData.p99).arg(modelData.count)
                }
            }
        }
    }
    SectionTitle { visible: page.gaming && page.steam; text: qsTr("Steam game profiles") }
    GameProfileCard { id: profile; tools: tools; visible: page.gaming && page.steam }
    ToolLink { destination: "steamgames"; visible: page.gaming }
    ToolLink { destination: "hardwarecenter"; visible: page.gaming }

    UI.Card {
        Layout.fillWidth: true
        visible: (tools.data.rows || []).length > 0
        clipContent: false
        Column {
            width: parent.width
            Repeater {
                model: tools.data.rows || []
                UI.SettingRow {
                    id: infoRow
                    required property var modelData
                    title: modelData.title
                    description: modelData.description
                    external: !!modelData.folder
                    onClicked: {
                        if (modelData.folder)
                            Qt.openUrlExternally(modelData.folder);
                    }
                    UI.ComboBox {
                        anchors.verticalCenter: parent.verticalCenter
                        Accessible.name: infoRow.title
                        visible: !!infoRow.modelData.choices
                        enabled: !tools.busy
                        model: Object.entries(infoRow.modelData.choices || {}).map(([k,v]) => ({text:v, value:k}))
                        currentIndex: model.findIndex(o => o.value === infoRow.modelData.current)
                        onActivated: i => tools.run(page.area, infoRow.modelData.key, infoRow.modelData.target, model[i].value)
                    }
                }
            }
        }
    }

    UI.Label {
        Layout.fillWidth: true
        visible: !page.desktop && !page.gaming && !tools.busy && !(tools.data.rows || []).length
        text: qsTr("No compatible devices reported data.")
    }

    ActionCard {
        visible: page.network && !!tools.data.download
        heading: qsTr("Internet download test")
        detail: qsTr("Downloads 25 MB from Cloudflare without saving a file. Data charges may apply.")
        button: qsTr("Run test")
        onRequested: tools.run(page.area, "download")
    }
    ToolLink { destination: "networkadvanced"; visible: page.network }

    Dialogs.FolderDialog {
        id: folder
        title: qsTr("Choose a folder for the temporary 128 MiB write test")
        onAccepted: tools.run(page.area, "write", selectedFolder.toString())
    }
    ActionCard {
        visible: page.storage
        heading: qsTr("Write speed test")
        detail: qsTr("Choose a local folder. Writes and removes a temporary 128 MiB file and measures the flush to disk.")
        button: qsTr("Choose folder…")
        onRequested: folder.open()
    }
    ActionCard {
        visible: page.storage && !!tools.data.trim
        heading: qsTr("Run TRIM")
        detail: qsTr("Release unused blocks on eligible mounted drives. May require administrator approval.")
        button: qsTr("Run now")
        onRequested: tools.run(page.area, "trim")
    }
    ActionCard {
        visible: page.storage && !!tools.data.firmware
        heading: qsTr("Device firmware")
        detail: qsTr("Check the local firmware catalog for updates without installing them.")
        button: qsTr("Check")
        onRequested: tools.run(page.area, "firmware")
    }
    ActionCard {
        visible: (page.gaming || page.power) && !!tools.data.monitor
        heading: qsTr("Task Manager")
        detail: qsTr("Follow live resource usage and running processes")
        button: qsTr("Open")
        onRequested: System.launch("prismos-taskmanager", ["--page", "performance"])
    }
    ActionCard {
        visible: page.power && !!tools.data.nvidia
        heading: qsTr("NVIDIA settings")
        detail: qsTr("GPU and power options available from the installed driver")
        button: qsTr("Open")
        onRequested: System.launch("nvidia-settings")
    }
    ToolLink { destination: "gamecontrollers"; visible: page.gaming }
    ToolLink { destination: "anticheat"; visible: page.gaming }
    ToolLink { destination: "steamgames"; visible: page.power && Compat32.gameModeInstalled }
    ToolLink { destination: "power"; visible: page.power }
    ModuleCard {
        plugin: "kcm_powerdevilprofilesconfig"
        supported: page.power && !!tools.data.charge
        heading: qsTr("Battery charging")
        detail: qsTr("Charge thresholds supported by your battery and power service")
    }
    ModuleCard {
        plugin: "kcm_kwinrules"
        supported: page.desktop
        heading: qsTr("Window rules and always on top")
        detail: qsTr("Add a rule for an app and choose Keep above other windows, placement or size.")
    }
    ModuleCard {
        plugin: "kcm_kwinoptions"
        supported: page.desktop
        heading: qsTr("Window behavior")
        detail: qsTr("Focus, title bar actions and window placement")
    }
    ModuleCard {
        plugin: "kcm_animations"
        supported: page.desktop
        heading: qsTr("Animations")
        detail: qsTr("Choose how windows open, close and move")
    }
    ModuleCard {
        plugin: "kcm_kwin_effects"
        supported: page.desktop
        heading: qsTr("Desktop effects")
        detail: qsTr("Manage visual effects available to the compositor")
    }
    ToolLink { destination: "shortcuts"; visible: page.desktop }
}
