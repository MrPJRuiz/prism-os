import QtQuick
import QtQuick.Layouts
import QtCore as Core
import WildOS.Settings
import WildOS.UI as UI

UI.Card {
    id: profile
    required property var tools
    Layout.fillWidth: true
    clipContent: false
    property int cap: 0
    property bool overlay: false
    property bool boost: false
    property bool compatibility: false
    property bool bypass: false
    readonly property bool canBoost: Compat32.gameModeInstalled && Compat32.gameMode && Compat32.steamDeb && !!tools.data.booster
    readonly property bool nvidia: !!tools.data.nvidia
    readonly property bool mango: !!tools.data.mango && Compat32.steamDeb
    readonly property string options: {
        const flags = [];
        if (cap && !compatibility) {
            flags.push("DXVK_FRAME_RATE=" + cap, "VKD3D_FRAME_RATE=" + cap);
        }
        if (compatibility)
            flags.push("PROTON_USE_WINED3D=1");
        if (nvidia && bypass)
            flags.push("__GL_SHADER_DISK_CACHE=0");
        if (mango && overlay && !compatibility)
            flags.push("MANGOHUD=1");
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
            title: qsTr("Steam launch options")
            description: qsTr("Save a preset by game name. Copy it into Steam → Properties → Launch Options. Keep a copy of any existing options.")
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
                model: [0, 30, 40, 60, 75, 90, 120, 144, 165, 180, 240, 360].map(v => ({value:v, text:v ? v + " FPS" : qsTr("Default")}))
                currentIndex: model.findIndex(p => p.value === profile.cap)
                onActivated: i => profile.cap = model[i].value
            }
        }
        Repeater {
            model: [
                {key:"compatibility", title:qsTr("Use OpenGL for older games"), detail:qsTr("Proton WineD3D compatibility mode. Can reduce performance."), show:true},
                {key:"boost", title:qsTr("Request GameMode"), detail:qsTr("Boost performance while the game runs"), show:profile.canBoost},
                {key:"overlay", title:qsTr("Performance overlay"), detail:qsTr("MangoHud for Vulkan games"), show:profile.mango && !profile.compatibility},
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
}
