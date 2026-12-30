import QtQuick
import QtCore as Core
import PrismOS.UI as UI

import "file:///usr/share/plasma/wallpapers/org.kde.image/contents/ui/PrismScene.js" as Prism
import "file:///usr/share/prismos/lock-ui" as LockUI
import "components"
import "components/messages.js" as Messages

// Prism OS sign-in screen for SDDM 0.21 (Qt 6). Visual spec: Lock.dc.html.
// SDDM provides the context objects sddm, userModel, sessionModel, keyboard
// and config. The controls are PrismOS.UI's; the greeter runs as the sddm
// user, which has no settings of its own, so they take the Glacier accent
// and the dark scheme.
Item {
    id: root
    readonly property bool light: wallpaper.period === "day" || wallpaper.period === "dawn"
    readonly property color ink: light ? "#151629" : "#ffffff"
    readonly property real unit: Math.min(width / 1672, height / 941)
    readonly property real zoom: Math.max(0.8, unit)
    Core.Settings { id: solar; location: "file:///run/prism-idle/sun.ini" }

    width: 1440
    height: 900

    LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    readonly property bool hasUserList: userModel.count > 0
    property int userIndex: hasUserList ? Math.max(0, Math.min(userModel.lastIndex, userModel.count - 1)) : -1
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property bool optionsOpen: false
    property bool busy: false
    property string failureMessage: ""
    // The hint the person set with their password, shown after a wrong one.
    property string passwordHint: ""
    property string infoMessage: ""
    // Set when PAM explains that signing in is blocked for now, so the
    // failure that follows does not claim the password was wrong.
    property bool blocked: false
    // What PAM said when it blocked the sign-in, as a plain sentence.
    property string blockedMessage: ""
    // The chosen account takes its PIN here (Settings > Accounts > Sign-in
    // options).
    readonly property bool pinNow: UI.System.pinSignIn !== undefined
        && UI.System.pinSignIn(hasUserList ? currentUserName : usernamePill.text.trim())
    // As on Windows, an account with a PIN is asked for the PIN alone, and
    // Sign-in options switches to the password.
    property bool usePassword: false
    readonly property bool pinMode: pinNow && !usePassword
    // Known once the PIN has been set or used under this version; then the
    // last digit signs in without Enter, as on Windows.
    readonly property int pinLength: pinMode && UI.System.pinLength !== undefined
        ? UI.System.pinLength(hasUserList ? currentUserName : usernamePill.text.trim()) : 0
    onCurrentUserNameChanged: {
        usePassword = false;
        // The chosen account's language, as greeter-access last saw it.
        if (UI.Translations !== undefined)
            UI.Translations.useAccount(currentUserName);
    }
    // An empty password and Enter go to the fingerprint reader for an
    // account with a finger enrolled (prismos-desktop's prismos-fingerprint
    // PAM profile). Whose finger is enrolled can't be seen from here, so the
    // hint follows the reader alone.
    property bool fingerprintReader: false
    // Advanced protection can ask for the password once after a restart
    // and again after some hours; until then the finger is turned down, so
    // it isn't offered.
    readonly property bool fingerprintNow: fingerprintReader && UI.System.fingerprintAllowed !== undefined
        && UI.System.fingerprintAllowed(hasUserList ? currentUserName : usernamePill.text.trim())
    property bool triedFingerprint: false

    // Values for the chosen user, read through a Repeater because SDDM's
    // models only expose their roles to delegates.
    property string currentUserName: ""
    property string currentRealName: ""
    property string currentIcon: ""
    property bool currentNeedsPassword: true
    // The guest session's account (Advanced protection > Guest session),
    // made without a password; only it is called guest and has none.
    property bool currentIsGuest: false
    property string currentSessionName: ""

    function signIn() {
        if (busy)
            return;
        const user = hasUserList ? currentUserName : usernamePill.text.trim();
        if (user.length === 0) {
            usernamePill.field.forceActiveFocus();
            return;
        }
        failureMessage = "";
        infoMessage = "";
        // Not when the failure arrives: SDDM can report one failure twice.
        blocked = false;
        blockedMessage = "";
        busy = true;
        triedFingerprint = fingerprintNow && passwordPill.text.length === 0;
        sddm.login(user, passwordPill.text, sessionIndex);
    }

    function focusPassword() {
        if (!hasUserList && usernamePill.text.length === 0)
            usernamePill.field.forceActiveFocus();
        else if (hasUserList && !currentNeedsPassword)
            passwordlessButton.forceActiveFocus();
        else
            passwordPill.field.forceActiveFocus();
    }

    Connections {
        target: sddm

        function onLoginFailed() {
            root.busy = false;
            root.failureMessage = root.blocked ? (root.blockedMessage.length > 0 ? root.blockedMessage : Messages.unavailable())
                : root.triedFingerprint ? Messages.fingerprintFailed() : root.pinMode ? Messages.wrongPin() : Messages.wrongPassword();
            root.passwordHint = root.blocked || root.triedFingerprint || root.pinMode ? "" : UI.System.passwordHint(root.hasUserList ? root.currentUserName : usernamePill.text.trim());
            root.infoMessage = "";
            passwordPill.text = "";
            passwordPill.shake();
            root.focusPassword();
        }

        function onLoginSucceeded() {
            fadeOut.start();
        }

        // PAM text is never shown raw; only a recognised reason that signing
        // in is blocked comes through, as a plain sentence.
        function onInformationMessage(message) {
            // pam_u2f, waiting for a security key added in Settings.
            if (/touch the device/i.test(String(message || ""))) {
                root.infoMessage = qsTr("Touch your security key");
                return;
            }
            const finger = Messages.fingerprint(message);
            if (finger !== null) {
                root.infoMessage = finger;
                return;
            }
            const plain = Messages.translate(message);
            if (plain.length > 0) {
                root.blocked = true;
                root.blockedMessage = plain;
                root.infoMessage = plain;
            }
        }
    }

    // Plain lists of the users and sessions for the choice menus, filled in
    // by the same delegates.
    property var users: []
    property var sessions: []

    Repeater {
        model: userModel
        delegate: Item {
            required property int index
            required property string name
            required property string realName
            required property string icon
            required property bool needsPassword
            readonly property bool chosen: index === root.userIndex
            readonly property bool guest: name === "guest" && !needsPassword
            visible: false
            onChosenChanged: sync()
            Component.onCompleted: {
                const list = root.users.slice();
                list[index] = { name: name, realName: realName, guest: guest };
                root.users = list;
                // The screen opens on the PC's own people, even after a
                // guest was the last to sign in.
                if (chosen && guest && userModel.count > 1) {
                    root.userIndex = index === 0 ? 1 : 0;
                    return;
                }
                sync();
            }
            function sync() {
                if (!chosen)
                    return;
                root.currentUserName = name;
                root.currentRealName = realName.length > 0 ? realName : name;
                root.currentIcon = icon;
                root.currentNeedsPassword = needsPassword;
                root.currentIsGuest = guest;
            }
        }
    }

    Repeater {
        model: sessionModel
        delegate: Item {
            required property int index
            required property string name
            readonly property bool chosen: index === root.sessionIndex
            visible: false
            onChosenChanged: if (chosen) root.currentSessionName = name
            Component.onCompleted: {
                const list = root.sessions.slice();
                list[index] = name;
                root.sessions = list;
                if (chosen)
                    root.currentSessionName = name;
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: UI.Style.lakeNavy
    }

    Item {
        id: scenery
        anchors.fill: parent

        Image {
            id: wallpaper

            readonly property real coverScale: implicitWidth > 0
                ? Math.max(scenery.width / implicitWidth, scenery.height / implicitHeight) : 1

            // object-fit: cover with object-position: center 45%, so the lake
            // keeps the same framing on every aspect ratio.
            width: implicitWidth * coverScale
            height: implicitHeight * coverScale
            x: scenery.width - width
            y: (scenery.height - height) * 0.45
            // Use the same local clock as the desktop without reading any user cache.
            property string period: Prism.period(solar)
            property string failedPeriod: ""
            Timer {
                interval: 30000
                running: true
                repeat: true
                onTriggered: wallpaper.period = Prism.period(solar)
            }
            onStatusChanged: if (status === Image.Error) failedPeriod = period
            source: {
                if (period !== failedPeriod)
                    return Prism.image(period);
                const configured = config.background ? String(config.background) : "";
                if (configured.length === 0)
                    return "";
                return configured.indexOf("/") === 0 ? "file://" + configured : configured;
            }
            asynchronous: false
            cache: false
            smooth: true
            mipmap: true
            opacity: status === Image.Ready ? 1 : 0
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: root.light ? "#26ffffff" : wallpaper.period === "sunset" ? "#ab100e23" : "#30070b19" }
                GradientStop { position: 0.69; color: "transparent" }
            }
        }
    }

    MouseArea {
        // Clicking empty space returns focus to the password field, so typing
        // always lands somewhere useful.
        anchors.fill: parent
        onClicked: {
            root.optionsOpen = false;
            root.focusPassword();
        }
    }

    // Straight after boot, the start-up animation's last moments play here
    // before the controls appear: see components/BootHandoff.qml.
    BootHandoff {
        id: handoff
        anchors.fill: parent
        input: passwordPill
        secondInput: usernamePill
    }

    Item {
        id: stage
        anchors.fill: parent
        opacity: handoff.stageOpacity

        Text {
            x: parent.width * 0.028
            y: parent.height * 0.03
            text: "△  Prism OS"
            font.family: "Albert Sans"
            font.pixelSize: 25 * root.zoom
            color: root.ink
        }
        LockUI.LocalWeather {
            anchors.right: parent.right
            anchors.rightMargin: parent.width * 0.03
            y: parent.height * 0.03
            limit: Math.min(360, root.width * 0.55 / root.zoom)
            transformOrigin: Item.TopRight
            scale: 0.72 * root.zoom
            ink: root.ink
        }
        Column {
            id: clock
            property date now: new Date()
            Timer { interval: 1000; repeat: true; running: true; onTriggered: clock.now = new Date() }
            x: signInBlock.x
            y: signInBlock.y - height - 45 * root.unit
            visible: y > root.height * 0.11 && signInBlock.keyboardShift === 0
            opacity: handoff.uiOpacity
            Row {
                spacing: 16 * root.unit
                Text {
                    id: digits
                    text: Qt.formatTime(clock.now, "h:mm AP").split(" ")[0]
                    color: root.ink
                    font.family: "Albert Sans"
                    font.weight: Font.ExtraLight
                    font.pixelSize: Math.round(147 * root.unit)
                }
                Text {
                    anchors.baseline: digits.baseline
                    text: Qt.formatTime(clock.now, "AP")
                    color: root.ink
                    font.family: "Albert Sans"
                    font.pixelSize: Math.round(35 * root.unit)
                    font.weight: Font.Light
                }
            }
            Text {
                text: Qt.formatDate(clock.now, "dddd, MMMM d")
                color: root.ink
                font.family: "Albert Sans"
                font.pixelSize: Math.round(32 * root.unit)
                font.weight: Font.Light
            }
        }

        Column {
            id: signInBlock

            // The on-screen keyboard covers the lower half of the screen,
            // where the password box sits, so the box rises above it while
            // it is up, as on Windows.
            readonly property real keyboardShift: {
                const panel = keyboardLoader.item;
                const keys = Qt.inputMethod.keyboardRectangle;
                if (!panel || !panel.wanted || !Qt.inputMethod.visible || keys.height <= 0) {
                    return 0;
                }
                return Math.min(0, root.height - keys.height - 24 - (y + (dock.y + dock.height) * scale));
            }

            width: Math.min(390, (root.width - 40) / root.zoom)
            transformOrigin: Item.TopLeft
            scale: Math.min(root.zoom, (root.height - 95) / Math.max(1, implicitHeight))
            x: Math.min(root.width * 0.076, (root.width - width * scale) / 2)
            y: Math.max(8, Math.min(root.height * (root.width < root.height ? 0.31 : 0.52), root.height - implicitHeight * scale - 80))
            spacing: 14
            opacity: handoff.uiOpacity
            transform: Translate {
                y: signInBlock.keyboardShift
                Behavior on y { NumberAnimation { duration: UI.Style.motionNormal; easing: UI.Style.easeOut } }
            }

            PasswordPill {
                id: usernamePill
                light: root.light
                visible: !root.hasUserList
                anchors.horizontalCenter: parent.horizontalCenter
                backdrop: scenery
                placeholder: qsTr("Username")
                secret: false
                showSubmit: false
                KeyNavigation.tab: passwordPill.field
                onSubmitted: passwordPill.field.forceActiveFocus()
            }

            LockUI.AccountDock {
                id: dock
                width: parent.width
                userName: root.hasUserList ? root.currentUserName : qsTr("Sign in")
                still: true
                ink: root.ink
                showAvatar: root.hasUserList
                picture: {
                    const icon = root.hasUserList ? root.currentIcon : "";
                    if (!icon || icon.endsWith("/sddm/faces/.face.icon"))
                        return "";
                    return icon.startsWith("/") ? "file://" + icon : icon;
                }
                selectable: root.hasUserList && !root.busy
                choices: root.users.map((user, index) => ({
                    text: user.realName || user.name,
                    shortcut: user.guest ? qsTr("Wiped when they sign out") : user.realName && user.realName !== user.name ? user.name : "",
                    checked: index === root.userIndex,
                    run: () => {
                        if (root.busy)
                            return;
                        passwordPill.text = "";
                        root.failureMessage = "";
                        root.infoMessage = "";
                        root.userIndex = index;
                        root.focusPassword();
                    }
                }))

                PasswordPill {
                    id: passwordPill
                    light: root.light
                    // An account without a password signs in with one button.
                    visible: !root.hasUserList || root.currentNeedsPassword
                    anchors.fill: parent
                    backdrop: scenery
                    focus: true
                    placeholder: root.pinMode ? qsTr("PIN") : qsTr("Password")
                    digits: root.pinMode
                    submitLabel: qsTr("Sign in")
                    busy: root.busy
                    onSubmitted: root.signIn()
                    onTextChanged: {
                        if (text.length > 0)
                            root.failureMessage = "";
                        if (root.pinLength > 0 && text.length === root.pinLength && !root.busy)
                            root.signIn();
                    }
                }

                UI.Button {
                    id: passwordlessButton
                    visible: !passwordPill.visible
                    anchors.fill: parent
                    kind: "primary"
                    size: "large"
                    busy: root.busy
                    text: qsTr("Sign in")
                    onClicked: root.signIn()
                    Keys.onReturnPressed: clicked()
                    Keys.onEnterPressed: clicked()
                }
            }

            Column {
                id: notices
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                spacing: 6
                visible: failureNotice.shown || hintNotice.shown || capsNotice.shown || infoNotice.shown || fingerprintNotice.shown || guestNotice.shown

                Notice {
                    id: failureNotice
                    shown: root.failureMessage.length > 0
                    text: root.failureMessage
                }
                Notice {
                    id: hintNotice
                    shown: root.failureMessage.length > 0 && root.passwordHint.length > 0
                    text: qsTr("Hint: %1").arg(root.passwordHint)
                    muted: true
                }
                Notice {
                    id: infoNotice
                    shown: root.infoMessage.length > 0 && root.failureMessage.length === 0
                    text: root.infoMessage
                }
                Notice {
                    id: fingerprintNotice
                    shown: root.fingerprintNow && passwordPill.visible && !root.busy && passwordPill.text.length === 0
                        && root.failureMessage.length === 0 && root.infoMessage.length === 0
                    text: qsTr("Or press Enter and touch the fingerprint reader")
                    muted: true
                }
                Notice {
                    id: guestNotice
                    shown: root.hasUserList && root.currentIsGuest && root.failureMessage.length === 0
                    text: qsTr("A clean desktop, wiped when you sign out.")
                    muted: true
                }
                Notice {
                    id: capsNotice
                    shown: keyboard.capsLock
                    text: qsTr("Caps Lock is on")
                    iconName: "caps-lock"
                    muted: true
                }
            }

            UI.Button {
                id: optionsLink
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.pinNow || sessionModel.count > 1 || (keyboard.layouts && keyboard.layouts.length > 1)
                kind: "text"
                textColor: root.ink
                text: root.optionsOpen ? qsTr("Hide sign-in options") : qsTr("Sign-in options")
                onClicked: root.optionsOpen = !root.optionsOpen
            }

            Column {
                id: options
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                visible: opacity > 0
                opacity: root.optionsOpen ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: UI.Style.motionFast; easing: UI.Style.easeOut } }

                ChoiceRow {
                    id: methodChoice
                    visible: root.pinNow
                    backdrop: scenery
                    iconName: "lock"
                    label: qsTr("Sign in with")
                    value: root.usePassword ? qsTr("Password") : qsTr("PIN")
                    choices: [false, true].map(password => ({
                        text: password ? qsTr("Password") : qsTr("PIN"),
                        checked: root.usePassword === password,
                        run: () => {
                            root.usePassword = password;
                            root.failureMessage = "";
                            passwordPill.text = "";
                            root.focusPassword();
                        }
                    }))
                }

                // Only offered when there is more than one way to sign in.
                ChoiceRow {
                    id: sessionChoice
                    visible: sessionModel.count > 1
                    backdrop: scenery
                    iconName: "desktop"
                    label: qsTr("Session")
                    value: root.currentSessionName
                    choices: root.sessions.map((name, index) => ({
                        text: name,
                        checked: index === root.sessionIndex,
                        run: () => {
                            root.sessionIndex = index;
                            root.focusPassword();
                        }
                    }))
                }

                ChoiceRow {
                    id: layoutChoice
                    visible: keyboard.layouts && keyboard.layouts.length > 1
                    backdrop: scenery
                    iconName: "keyboard"
                    label: qsTr("Keyboard")
                    value: visible && keyboard.layouts[keyboard.currentLayout]
                           ? keyboard.layouts[keyboard.currentLayout].longName : ""
                    choices: {
                        const list = [];
                        const layouts = keyboard.layouts || [];
                        for (let i = 0; i < layouts.length; ++i) {
                            const index = i;
                            list.push({
                                text: layouts[i].longName,
                                checked: index === keyboard.currentLayout,
                                run: () => {
                                    keyboard.currentLayout = index;
                                    root.focusPassword();
                                }
                            });
                        }
                        return list;
                    }
                }
            }
        }

        Row {
            anchors.right: parent.right
            transformOrigin: Item.BottomRight
            scale: Math.max(1, root.unit)
            anchors.rightMargin: 28
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 26
            spacing: 10

            RoundButton {
                id: keyboardButton
                visible: keyboardLoader.status === Loader.Ready
                backdrop: scenery
                checkable: true
                checked: keyboardLoader.item ? keyboardLoader.item.wanted : false
                iconName: "accessibility"
                label: checked ? qsTr("Hide on-screen keyboard") : qsTr("Show on-screen keyboard")
                onClicked: {
                    keyboardLoader.item.wanted = !keyboardLoader.item.wanted;
                    root.focusPassword();
                    if (keyboardLoader.item.wanted)
                        Qt.inputMethod.show();
                    else
                        Qt.inputMethod.hide();
                }
            }

            RoundButton {
                id: powerButton

                // Only what this computer can do is offered, in the order
                // Windows lists them.
                readonly property var actions: {
                    const list = [];
                    if (sddm.canSuspend)
                        list.push({ text: qsTr("Sleep"), icon: "moon", run: () => sddm.suspend() });
                    if (sddm.canHibernate)
                        list.push({ text: qsTr("Hibernate"), icon: "hibernate", run: () => sddm.hibernate() });
                    if (sddm.canPowerOff)
                        list.push({ text: qsTr("Shut down"), icon: "power", run: () => sddm.powerOff() });
                    if (sddm.canReboot)
                        list.push({ text: qsTr("Restart"), icon: "restart", run: () => sddm.reboot() });
                    return list;
                }

                visible: actions.length > 0
                backdrop: scenery
                iconName: "power"
                label: qsTr("Power")
                checked: powerMenu.opened
                onClicked: powerMenu.opened ? powerMenu.close() : powerMenu.open()

                UI.Menu {
                    id: powerMenu
                    x: powerButton.width - width
                    y: -height - 10
                }

                Instantiator {
                    model: powerButton.actions
                    delegate: UI.MenuItem {
                        required property var modelData
                        // The power menu's rows are 40px (PowerMenu.dc).
                        implicitHeight: 40
                        text: modelData.text
                        iconName: modelData.icon
                        onTriggered: modelData.run()
                    }
                    onObjectAdded: (index, object) => powerMenu.insertItem(index, object)
                    onObjectRemoved: (index, object) => powerMenu.removeItem(object)
                }
            }
        }
    }

    Loader {
        id: keyboardLoader
        anchors.left: parent.left
        anchors.right: parent.right
        height: item ? item.height : 0
        y: parent.height - height
        z: 10
        source: "components/VirtualKeyboard.qml"
    }

    NumberAnimation {
        id: fadeOut
        target: stage
        property: "opacity"
        to: 0
        duration: Math.min(100, UI.Style.motionNormal)
        easing.type: UI.Style.easeExit
    }

    // The accessibility shortcuts from Settings > Accessibility, here before
    // anyone has signed in. This screen's KWin has no global shortcuts, so
    // the magnifier keys are handled here too. What the last person to sign
    // out left on is copied to this screen's own settings
    // (/usr/libexec/prismos/greeter-access), so it comes back on here.
    UI.AccessShortcuts {
        id: access
        magnifier: true
        onKeyboardRequested: {
            if (keyboardLoader.item)
                keyboardButton.clicked();
        }
    }

    Component.onCompleted: {
        focusPassword();
        access.restore();
        // Asking fprintd starts it, which can take a moment; the screen is
        // up first.
        Qt.callLater(() => root.fingerprintReader = UI.System.fingerprintReader !== undefined && UI.System.fingerprintReader());
        if (access.keyboardOn && keyboardLoader.item) {
            keyboardLoader.item.wanted = true;
            Qt.inputMethod.show();
        }
    }
}
