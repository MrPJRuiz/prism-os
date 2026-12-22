import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import PrismOS.Settings
import PrismOS.UI as UI

PageScroll {
    id: page
    property var saved: ({})
    property var draft: ({ users: [], password: false, sftp: true, boot: true, forward: false, port: 22, idle: 0, tries: 3, address: "" })
    property int selected: 0
    property string view: "main"
    property bool initial: true
    property bool advanced: false
    property bool dirty: false
    property bool restricted: false
    property string peers: ""
    readonly property var account: draft.users[selected] || ({ name: "", keys: [], only: false })
    readonly property var net: NetworkSettings.current
    readonly property bool home: Firewall.enabled && Firewall.loaded && Firewall.networks[net.uuid] === "home"
    readonly property bool running: saved.active === true
    readonly property bool stepOne: view === "start"
    readonly property bool mainView: view === "main"
    readonly property bool canConnect: running && home && !!net.address && !dirty
    readonly property string destination: account.name + "@" + (net.address || "")
    readonly property string command: account.only
        ? "sftp " + (draft.port === 22 ? "" : "-P " + draft.port + " ") + destination
        : "ssh " + (draft.port === 22 ? "" : "-p " + draft.port + " ") + destination

    function go(where) {
        view = where
        page.contentY = 0
        notice.hide()
    }
    function reset() {
        Firewall.refresh()
        saved = Firewall.sshSettings()
        initial = !saved.users
        draft = initial ? { users: [{ name: System.userName, keys: [], only: false }],
                            password: false, sftp: true, boot: true, forward: false, port: 22, idle: 0, tries: 3, address: "" }
                        : JSON.parse(JSON.stringify(saved))
        selected = 0
        restricted = !!draft.address
        dirty = false
        advanced = false
        go(initial ? "start" : "main")
    }
    function change(field, value) {
        let next = Object.assign({}, draft)
        next[field] = value
        draft = next
        dirty = true
    }
    function updateUser(field, value) {
        let users = draft.users.slice()
        let u = Object.assign({}, account)
        u[field] = value
        users[selected] = u
        change("users", users)
    }
    function warn(message) {
        notice.show(qsTr("Check your SSH settings"), message, true)
        page.contentY = 0
    }
    function save(on) {
        if (restricted && !draft.address) return warn(qsTr("Enter an IP address or choose the home network."))
        if (!draft.password && draft.users.some(u => !u.keys.length))
            return warn(qsTr("Add a public key for each user or allow password sign-in."))
        if (!draft.sftp && draft.users.some(u => u.only))
            return warn(qsTr("File-only accounts require SFTP."))
        if (on && !Firewall.enabled) return warn(qsTr("Turn on the firewall first."))
        Firewall.configureSsh(draft, on)
    }
    function copyCommand() {
        clip.text = command
        clip.selectAll()
        clip.copy()
        notice.show(qsTr("Connection command copied"), command, false)
    }
    Component.onCompleted: reset()
    TextInput { id: clip; visible: false }
    Connections {
        target: Firewall
        function onFailed(message) { page.warn(message) }
        function onDone(what) {
            if (what === "ssh") {
                page.reset()
                notice.show(page.running ? qsTr("SSH is on") : qsTr("SSH is off"),
                            page.running && !page.home ? qsTr("Choose Home in Firewall to allow incoming connections.") : qsTr("Settings saved."), false)
            }
        }
    }
    FileDialog {
        id: picker
        title: qsTr("Import a public key")
        nameFilters: ["Public keys (*.pub)"]
        onAccepted: {
            publicKey.text = Firewall.readPublicKey(selectedFile)
            if (!publicKey.text) page.warn(qsTr("Choose a readable .pub file."))
        }
    }
    component Group: UI.Card {
        Layout.fillWidth: true
    }
    component SSHRow: UI.SettingRow {
        width: parent.width
        minHeight: 54
    }
    component SwitchRow: SSHRow {
        id: option
        required property string field
        UI.Toggle {
            checked: !!page.draft[option.field]
            text: checked ? qsTr("On") : qsTr("Off")
            onToggled: page.change(option.field, checked)
        }
    }
    component NumberRow: SSHRow {
        id: numberOption
        required property string field
        UI.TextField {
            width: 100
            text: String(page.draft[numberOption.field])
            maximumLength: 5
            validator: RegularExpressionValidator { regularExpression: /[0-9]{0,5}/ }
            onTextEdited: page.change(numberOption.field, text.length ? Number(text) : -1)
        }
    }

    Notice { id: notice; Layout.fillWidth: true }
    UI.Label {
        visible: Firewall.busy
        text: Firewall.step || qsTr("Applying SSH settings…")
    }
    ColumnLayout {
        visible: page.stepOne
        enabled: !Firewall.busy
        Layout.fillWidth: true
        spacing: 18
        SectionTitle { text: qsTr("Step 1 of 2") }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 5
            radius: 3
            color: UI.Style.tone(0.12)
            Rectangle { width: parent.width / 2; height: parent.height; radius: 3; color: UI.Style.accent }
        }
        UI.Label { text: qsTr("Set up SSH"); size: 26; font.bold: true }
        UI.Label { text: qsTr("Choose how to sign in from another computer.") }
        Repeater {
            model: 2
            Group {
                id: choice
                required property int index
                readonly property bool password: index === 1
                tinted: page.draft.password === password
                SSHRow {
                    divider: false
                    minHeight: 92
                    interactive: true
                    title: choice.password ? qsTr("Username and password") : qsTr("SSH key  ·  Recommended")
                    description: choice.password ? qsTr("Use your existing Prism OS account password.") : qsTr("Add a public key from the computer you’ll use to connect.")
                    status: page.draft.password === choice.password ? qsTr("Selected") : ""
                    onClicked: page.change("password", choice.password)
                    UI.RadioButton {
                        checked: page.draft.password === choice.password
                        onClicked: page.change("password", choice.password)
                    }
                }
            }
        }
        UI.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: qsTr("SSH stays off until you finish. Prism will install OpenSSH and manage its service, keys and firewall rules.")
        }
        RowLayout {
            Layout.alignment: Qt.AlignRight
            UI.Button { text: qsTr("Cancel"); onClicked: Navigator.open("firewall") }
            UI.Button { kind: "primary"; text: qsTr("Next"); onClicked: page.go("main") }
        }
    }
    ColumnLayout {
        visible: page.mainView
        enabled: !Firewall.busy
        Layout.fillWidth: true
        spacing: 12
        SectionTitle { visible: page.initial; text: qsTr("Step 2 of 2  ·  Review access") }
        Group {
            visible: !!page.net.uuid && Firewall.enabled
            SSHRow {
                title: qsTr("Network type")
                description: qsTr("Only choose Home for a network you trust. Work and Public block SSH.")
                Segmented {
                    options: [{ value: "home", text: qsTr("Home") }, { value: "work", text: qsTr("Work") }, { value: "public", text: qsTr("Public") }]
                    value: Firewall.networks[page.net.uuid] || ""
                    onPicked: v => Firewall.setKind(page.net.uuid, v)
                }
            }
        }
        Group {
            SSHRow {
                title: qsTr("SSH server")
                description: !Firewall.enabled ? qsTr("Turn on the firewall before enabling SSH.")
                    : !page.home ? qsTr("Remote access is blocked until you select Home above.")
                    : qsTr("Allow remote access on trusted home networks.")
                UI.Toggle {
                    visible: !page.initial
                    checked: page.running
                    text: checked ? qsTr("On") : qsTr("Off")
                    onToggled: {
                        if (checked) page.save(true)
                        else Firewall.setService("ssh", false)
                    }
                }
            }
        }
        Group {
            visible: page.canConnect
            tinted: true
            SSHRow {
                title: qsTr("Connect from another computer")
                description: page.command
                UI.Button { text: qsTr("Copy"); onClicked: page.copyCommand() }
            }
        }
        SectionTitle { text: qsTr("Sign-in options") }
        Group {
            Column {
                width: parent.width
                SSHRow {
                    title: qsTr("Allowed users")
                    status: page.draft.users.map(u => u.name).join(", ")
                    chevron: true
                    onClicked: page.go("users")
                }
                SSHRow {
                    title: qsTr("Authorized computers")
                    description: page.account.name
                    status: page.account.keys.length === 1 ? qsTr("1 key") : page.account.keys.length ? qsTr("%1 keys").arg(page.account.keys.length) : qsTr("Add a key")
                    chevron: true
                    onClicked: page.go("keys")
                }
                SwitchRow { title: qsTr("Allow password sign-in"); description: qsTr("Use the password for each allowed Prism OS account."); field: "password" }
                SwitchRow { title: qsTr("Allow SFTP file transfers"); description: qsTr("Use the same port, accounts and keys as SSH."); field: "sftp" }
            }
        }
        SectionTitle { text: qsTr("Connection") }
        Group {
            Column {
                width: parent.width
                NumberRow { title: qsTr("SSH port"); field: "port" }
                SSHRow {
                    title: qsTr("Network access")
                    UI.ComboBox {
                        width: 225
                        model: [{text: qsTr("Home networks only"), value: false}, {text: qsTr("One device at home"), value: true}]
                        currentIndex: page.restricted ? 1 : 0
                        onActivated: { page.restricted = currentIndex === 1; page.change("address", "") }
                    }
                }
                SSHRow {
                    visible: page.restricted
                    title: qsTr("Allowed IP address")
                    UI.TextField { width: 230; placeholderText: "192.168.1.10"; text: page.draft.address; onTextEdited: page.change("address", text.trim()) }
                }
                SwitchRow { title: qsTr("Start SSH on boot"); field: "boot" }
            }
        }
        Group {
            Column {
                width: parent.width
                SSHRow {
                    title: qsTr("Advanced settings")
                    chevron: true
                    onClicked: { page.advanced = !page.advanced; if (page.advanced) page.peers = Firewall.sshConnections(page.saved.port || 22) }
                }
                Column {
                    visible: page.advanced
                    width: parent.width
                    NumberRow { title: qsTr("Maximum sign-in attempts"); description: qsTr("1–10 per connection"); field: "tries" }
                    NumberRow { title: qsTr("Idle session timeout"); description: qsTr("Minutes, 0 for no timeout"); field: "idle" }
                    SwitchRow { title: qsTr("TCP forwarding"); description: qsTr("Unavailable for file-only users."); field: "forward" }
                    SSHRow { title: qsTr("Root sign-in"); status: qsTr("Blocked") }
                    SSHRow {
                        title: qsTr("Active connections")
                        visible: page.running
                        description: page.peers
                        UI.Button { text: qsTr("Refresh"); onClicked: page.peers = Firewall.sshConnections(page.saved.port) }
                    }
                    SSHRow { title: qsTr("Sign-in history"); chevron: true; onClicked: Navigator.open("history") }
                }
            }
        }
        RowLayout {
            Layout.alignment: Qt.AlignRight
            visible: page.dirty || page.initial
            UI.Button { text: page.initial ? qsTr("Back") : qsTr("Discard"); onClicked: page.reset() }
            UI.Button { kind: "primary"; text: page.initial ? qsTr("Enable SSH") : qsTr("Apply changes"); onClicked: page.save(page.initial || page.running) }
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        visible: page.view === "keys" || page.view === "users"
        spacing: 14
        UI.LinkButton { text: qsTr("‹  Back to SSH"); onClicked: page.go("main") }
        SectionTitle { text: page.view === "keys" ? qsTr("Authorized computers") : qsTr("Allowed users") }
        Group {
            SSHRow {
                title: qsTr("Account")
                UI.ComboBox {
                    width: 200
                    model: page.draft.users.map(u => ({text: u.name, value: u.name}))
                    currentIndex: page.selected
                    onActivated: { page.selected = currentIndex; publicKey.clear(); computer.clear() }
                }
            }
        }
        ColumnLayout {
            visible: page.view === "users"
            Layout.fillWidth: true
            Group {
                Column {
                    width: parent.width
                    SSHRow {
                        title: qsTr("File transfers only")
                        description: qsTr("Only SFTP, with this user’s normal file permissions. No terminal or forwarding.")
                        UI.Toggle {
                            checked: !!page.account.only
                            onToggled: { if (checked) page.change("sftp", true); page.updateUser("only", checked) }
                        }
                    }
                    SSHRow { title: qsTr("Authorized computers"); chevron: true; onClicked: page.go("keys") }
                    SSHRow {
                        title: qsTr("Remove SSH access")
                        UI.Button {
                            text: qsTr("Remove")
                            enabled: page.draft.users.length > 1
                            onClicked: {
                                const users = page.draft.users.filter(u => u.name !== page.account.name)
                                page.selected = 0
                                page.change("users", users)
                            }
                        }
                    }
                }
            }
            RowLayout {
                UI.TextField { id: username; Layout.fillWidth: true; placeholderText: qsTr("Existing local username"); maximumLength: 32 }
                UI.Button {
                    text: qsTr("Add user")
                    enabled: !!username.text.trim()
                    onClicked: {
                        const n = username.text.trim()
                        if (page.draft.users.some(u => u.name === n)) return page.warn(qsTr("Already allowed."))
                        page.change("users", page.draft.users.concat([{name:n, keys:[], only:false}]))
                        page.selected = page.draft.users.length - 1
                        username.clear()
                    }
                }
            }
        }
        ColumnLayout {
            visible: page.view === "keys"
            Layout.fillWidth: true
            spacing: 14
            Repeater {
                model: page.account.keys
                Group {
                    id: computerRow
                    required property var modelData
                    required property int index
                    SSHRow {
                        title: computerRow.modelData.label
                        description: computerRow.modelData.fingerprint || qsTr("Pending approval")
                        UI.Button {
                            text: qsTr("Revoke access")
                            onClicked: page.updateUser("keys", page.account.keys.filter((k, i) => i !== computerRow.index))
                        }
                    }
                }
            }
            SectionTitle { text: qsTr("Add a computer") }
            UI.TextField { id: computer; Layout.fillWidth: true; placeholderText: qsTr("Computer name"); maximumLength: 60 }
            UI.TextField { id: publicKey; Layout.fillWidth: true; placeholderText: qsTr("Paste an Ed25519 public key here"); maximumLength: 4096 }
            RowLayout {
                UI.Button { text: qsTr("Paste"); onClicked: { publicKey.clear(); publicKey.paste() } }
                UI.Button { text: qsTr("Import .pub file"); onClicked: picker.open() }
            }
            UI.Label { text: qsTr("Keep the private key on the other computer.") }
            UI.Button {
                kind: "primary"
                text: qsTr("Add computer")
                enabled: !!computer.text.trim() && !!publicKey.text.trim()
                onClicked: {
                    const key = publicKey.text.trim().split(/\s+/)
                    if (key.length < 2 || !["ssh-ed25519","sk-ssh-ed25519@openssh.com"].includes(key[0]))
                        return page.warn(qsTr("Choose an Ed25519 public key."))
                    page.updateUser("keys", page.account.keys.concat([{label:computer.text.trim(),key:key[0]+" "+key[1]}]))
                    publicKey.clear()
                    computer.clear()
                }
            }
        }
        UI.Label { text: qsTr("Review and apply changes on the SSH page.") }
        UI.Button { text: qsTr("Review changes"); onClicked: page.go("main") }
    }
}
