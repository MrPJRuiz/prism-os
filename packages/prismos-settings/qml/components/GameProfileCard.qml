import QtQuick
import QtQuick.Layouts
import QtCore as Core
import PrismOS.Settings
import PrismOS.UI as UI

UI.Card {
    id: profile
    required property var tools
    Layout.fillWidth: true
    clipContent: false
    property int cap: 0
    property bool overlay: false
    property bool boost: canBoost
    property bool record: false
    onGameIdChanged: record = false
    readonly property var display: Displays.outputs.find(o => o.enabled && o.primary) || Displays.outputs.find(o => o.enabled)
    readonly property int hz: display ? Math.round(Number(display.rate)) || 0 : 0
    readonly property int suggested: hz > 0 ? Math.min(360, hz) : 0
    readonly property var limits: [...new Set([0, 30, 40, 60, 75, 90, 120, 144, 165, 180, 240, 360, suggested, cap])].sort((a,b) => a-b)
    function selectApp(app, flatpak) {
        const matches = accounts.filter(a => a.flatpak === flatpak && a.games.some(g => g.app === app));
        const owner = matches.find(a => a.value === accountId) || (matches.length === 1 ? matches[0] : null);
        gameId = "";
        accountId = owner ? owner.value : "";
        if (owner)
            gameId = owner.games.find(g => g.app === app).value;
    }
    property bool compatibility: false
    property bool bypass: false
    property string accountId: ""
    property string gameId: ""
    property string pending: ""
    readonly property var accounts: steam.data.accounts || []
    readonly property var account: accounts.find(a => a.value === accountId) || (accounts.length === 1 && !accountId ? accounts[0] : null)
    readonly property var games: account ? account.games : []
    readonly property var selected: games.find(g => g.value === gameId)
    readonly property bool locked: !!pending || steam.busy
    readonly property bool nativeClient: Compat32.steamDeb && (!account || !account.flatpak)
    readonly property bool canBoost: Compat32.gameModeInstalled && Compat32.gameMode && nativeClient && !!tools.data.booster
    readonly property bool nvidia: !!tools.data.nvidia
    readonly property bool mango: !!tools.data.mango && nativeClient

    HardwareTools {
        id: steam
        onChanged: {
            if (!busy)
                profile.pending = "";
        }
    }
    onVisibleChanged: {
        if (visible && !locked)
            steam.run("steam");
        if (!visible)
            pending = "";
    }
    Component.onCompleted: {
        if (visible)
            steam.run("steam");
    }
    Connections {
        target: profile.tools
        function onChanged() {
            if (profile.visible && !profile.tools.busy && !profile.locked)
                steam.run("steam");
        }
    }
    function submit(action) {
        pending = action;
        steam.run("steam", action, gameId, action === "apply" ? options : "");
    }
    readonly property string options: {
        const flags = [];
        if (cap && !compatibility) {
            flags.push("DXVK_FRAME_RATE=" + cap, "VKD3D_FRAME_RATE=" + cap);
        }
        if (compatibility)
            flags.push("PROTON_USE_WINED3D=1");
        if (nvidia && bypass)
            flags.push("__GL_SHADER_DISK_CACHE=0");
        if (mango && !compatibility && (overlay || (record && selected && selected.record))) {
            flags.push("MANGOHUD=1");
            if (record && selected && selected.record)
                flags.push(selected.record);
        }
        if (boost && canBoost)
            flags.push(tools.data.booster);
        flags.push("%command%");
        return flags.join(" ");
    }

    Core.Settings {
        id: saved
        category: "SteamProfiles"
        property string profiles: "[]"
    }
    readonly property var presets: {
        try {
            return JSON.parse(saved.profiles).filter(p => p && typeof p.name === "string");
        } catch (error) {
            return [];
        }
    }
    Column {
        width: parent.width
        UI.SettingRow {
            title: qsTr("Steam account")
            description: !profile.accounts.length ? qsTr("Sign in to Steam, install a game, then refresh this page.")
                : qsTr("Choose the Steam account to update")
            UI.ComboBox {
                anchors.verticalCenter: parent.verticalCenter
                Accessible.name: qsTr("Steam account")
                visible: profile.accounts.length > 0
                enabled: !profile.locked
                model: profile.accounts
                currentIndex: profile.account ? model.findIndex(a => a.value === profile.account.value) : -1
                onActivated: i => {
                    profile.gameId = "";
                    profile.accountId = model[i].value;
                }
            }
        }
        UI.SettingRow {
            visible: !!profile.account
            title: qsTr("Installed game")
            description: !profile.games.length ? qsTr("No installed games found. Install a game and refresh.")
                : profile.selected ? profile.selected.text : qsTr("Choose a game to apply your preset")
            UI.ComboBox {
                anchors.verticalCenter: parent.verticalCenter
                width: 240
                Accessible.name: qsTr("Installed game")
                enabled: !profile.locked && profile.games.length > 0
                model: [{text: qsTr("Choose a game"), value: ""}].concat(profile.games)
                currentIndex: Math.max(0, model.findIndex(g => g.value === profile.gameId))
                onActivated: i => profile.gameId = model[i].value
            }
        }
        Column {
            width: parent.width
            enabled: !profile.locked
            UI.SettingRow {
                title: qsTr("Recommended starting point")
                description: (profile.suggested ? qsTr("Match the primary display at %1 Hz for DXVK and VKD3D games.").arg(profile.hz) : qsTr("No refresh rate reported. Keep the game’s frame limit."))
                    + " " + (profile.canBoost ? qsTr("Request GameMode during play.") : qsTr("Keep the current power policy."))
                UI.Button {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Use suggestion")
                    enabled: !!profile.suggested || profile.canBoost
                    onClicked: {
                        profile.cap = profile.suggested;
                        profile.boost = profile.canBoost;
                        profile.compatibility = false;
                        profile.bypass = false;
                    }
                }
            }
            UI.SettingRow {
                title: qsTr("Steam launch options")
                description: qsTr("Pick a saved preset or adjust the options below. Apply updates only the selected game.")
                UI.ComboBox {
                    anchors.verticalCenter: parent.verticalCenter
                    Accessible.name: qsTr("Saved presets")
                    model: [{text: qsTr("New preset"), value: -1}].concat(profile.presets.map((p,i) => ({text:p.name, value:i})))
                    onActivated: i => {
                        const p = profile.presets[i - 1] || {};
                        game.text = p.name || "";
                        profile.cap = Number.isInteger(p.cap) && p.cap > 0 && p.cap <= 360 ? p.cap : 0;
                        profile.compatibility = !!p.compatibility;
                        profile.overlay = !!p.overlay;
                        profile.boost = !!p.boost;
                        profile.bypass = !!p.bypass;
                    }
                }
            }
            UI.SettingRow {
                title: qsTr("Frame limit")
                description: qsTr("For Proton games using DXVK or VKD3D")
                enabled: !profile.compatibility
                UI.ComboBox {
                    anchors.verticalCenter: parent.verticalCenter
                    Accessible.name: qsTr("Frame limit")
                    model: profile.limits.map(v => ({value:v, text:v ? v + " FPS" : qsTr("Default")}))
                    currentIndex: model.findIndex(p => p.value === profile.cap)
                    onActivated: i => profile.cap = model[i].value
                }
            }
            Repeater {
                model: [
                    {key:"compatibility", title:qsTr("Use OpenGL for older games"), detail:qsTr("Proton WineD3D compatibility mode. Can reduce performance."), show:true},
                    {key:"boost", title:qsTr("Request GameMode"), detail:qsTr("Boost performance while the game runs"), show:profile.canBoost},
                    {key:"overlay", title:qsTr("Performance overlay"), detail:qsTr("MangoHud for Vulkan games"), show:profile.mango && !profile.compatibility},
                    {key:"record", title:qsTr("Record performance"), detail:qsTr("MangoHud records 60 seconds on each Vulkan launch until you apply without recording or restore. This overrides custom MangoHud settings."), show:profile.mango && !profile.compatibility && !!profile.selected && !!profile.selected.record},
                    {key:"bypass", title:qsTr("Bypass NVIDIA shader cache"), detail:qsTr("Troubleshoot rendering without deleting cached files"), show:profile.nvidia}
                ]
                UI.SettingRow {
                    required property var modelData
                    visible: modelData.show
                    title: modelData.title
                    description: modelData.detail
                    UI.Toggle {
                        anchors.verticalCenter: parent.verticalCenter
                        Accessible.name: modelData.title
                        checked: profile[modelData.key]
                        onToggled: profile[modelData.key] = checked
                    }
                }
            }
            UI.SettingRow {
                title: qsTr("Preset name")
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    UI.TextField {
                        id: game
                        width: 156
                        maximumLength: 48
                        placeholderText: qsTr("Game name")
                        accessibleName: qsTr("Game name")
                    }
                    UI.Button {
                        text: qsTr("Save")
                        enabled: !!game.text.trim()
                        onClicked: {
                            const name = game.text.trim();
                            saved.profiles = JSON.stringify([{name:name, cap:profile.cap, compatibility:profile.compatibility,
                                overlay:profile.overlay, boost:profile.boost, bypass:profile.bypass}].concat(profile.presets.filter(p => p.name !== name)));
                        }
                    }
                    UI.Button {
                        text: qsTr("Remove")
                        visible: profile.presets.some(p => p.name === game.text.trim())
                        onClicked: {
                            saved.profiles = JSON.stringify(profile.presets.filter(p => p.name !== game.text.trim()));
                            game.clear();
                        }
                    }
                }
            }
            UI.SettingRow {
                title: qsTr("Launch options")
                description: profile.options
                UI.Button {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Copy")
                    onClicked: profile.tools.copyOptions(profile.options)
                }
            }
        }
        UI.SettingRow {
            visible: !!profile.selected || !!steam.message || !!profile.pending
            title: profile.pending === "apply" ? qsTr("Applying preset…") : profile.pending ? qsTr("Restoring launch options…") : qsTr("Game launch options")
            description: steam.message || (profile.pending
                ? qsTr("Checking game activity and updating Steam. This can take up to a minute.")
                : qsTr("Apply and Restore restart Steam only if it’s open and idle. Close any running games first."))
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                UI.Button {
                    text: qsTr("Restore")
                    visible: !!profile.selected && profile.selected.applied && !profile.pending
                    enabled: !profile.locked
                    onClicked: profile.submit("restore")
                }
                UI.Button {
                    text: qsTr("Apply preset")
                    visible: !!profile.selected && !profile.pending
                    enabled: !profile.locked && profile.options !== "%command%"
                    onClicked: profile.submit("apply")
                }
            }
        }
    }
}
