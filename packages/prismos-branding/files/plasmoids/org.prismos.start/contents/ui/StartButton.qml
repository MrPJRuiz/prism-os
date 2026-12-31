import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.sessions as Sessions
import org.kde.kirigami as Kirigami
import PrismOS.UI as UI
import org.prismos.shell as PrismOS

MouseArea {
    id: button

    required property PlasmoidItem launcher

    property bool wasExpanded: false
    // The taskbar's size (Settings > Personalisation > Taskbar): 1 at
    // Standard, and everything here in proportion.
    readonly property real s: PrismOS.TaskbarStyle.scale

    readonly property bool withSearch: !PrismOS.TaskbarStyle.vertical && Screen.width >= 960
    readonly property real slot: Math.round(46 * s)
    Layout.minimumWidth: withSearch ? slot * 2 : slot
    Layout.preferredWidth: Layout.minimumWidth
    Layout.maximumWidth: Layout.minimumWidth
    Layout.minimumHeight: Math.round(46 * s)
    Layout.preferredHeight: Math.round(46 * s)

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    Accessible.name: qsTr("Start")
    Accessible.role: Accessible.Button

    // Remembering the state at press time stops a click that closes the popup
    // (it loses focus first) from immediately opening it again.
    onContainsMouseChanged: if (containsMouse) launcher.checkUpdateWaiting()

    onPressed: mouse => {
        if (mouse.button === Qt.LeftButton) {
            wasExpanded = launcher.expanded;
        }
    }
    onClicked: mouse => {
        if (mouse.button === Qt.RightButton) {
            openShortcutMenu(false);
        } else {
            launcher.expanded = !wasExpanded;
        }
    }

    // Win+X (KWin's org.prismos.windowkeys) opens the menu here, on the
    // taskbar of the screen in use, or the main screen's when that one has
    // none.
    readonly property string screenName: Screen.name

    Connections {
        target: PrismOS.ShellRequests
        function onOpenRequested(what: string, screen: string): void {
            if (what !== "startmenu") {
                return;
            }
            const containment = Plasmoid.containment;
            if (screen ? screen !== button.screenName : !containment || containment.screen !== 0) {
                return;
            }
            PrismOS.ShellRequests.answer();
            if (shortcutMenu.visible) {
                shortcutMenu.close();
            } else {
                button.launcher.expanded = false;
                button.openShortcutMenu(true);
            }
        }
    }

    // The taskbar is given the keyboard while the menu opened from Win+X is
    // up, so its letters and arrows reach it.
    property bool tookKeyboard: false

    // A right click gives the power-user list Windows keeps on Win+X
    // (MenusShell.dc "Start button"): every row is reachable elsewhere too,
    // and an app that is not installed is left out. Each row has the letter
    // Windows gives it there; opened from the keyboard they are underlined.
    function openShortcutMenu(fromKeyboard: bool): void {
        const start = launcher;
        const session = start.session;
        const has = id => start.appRow(id) >= 0;
        const entries = [];
        const steamId = has("steam.desktop") ? "steam.desktop" : "org.sysvoid.PrismSteam.desktop";
        if (has(steamId)) {
            entries.push({ text: qsTr("Steam"), icon: "steam", run: () => start.launchApp(steamId, "") });
        }
        if (start.hasPrismSettings) {
            entries.push({ text: qsTr("Gaming"), icon: "games", run: () => start.openSettingsPage("gaming") });
            entries.push({ text: qsTr("Apps"), icon: "menu-apps", accessKey: "P", run: () => start.openSettingsPage("installedapps") });
        }
        if (has("org.prismos.taskmanager.desktop")) {
            entries.push({ text: qsTr("Task Manager"), icon: "menu-task-manager", accessKey: "T", shortcut: qsTr("Ctrl+Shift+Esc"),
                run: () => start.launchApp("org.prismos.taskmanager.desktop", "") });
        }
        if (start.hasPrismSettings) {
            entries.push({ text: qsTr("Settings"), icon: "menu-settings", accessKey: "N", shortcut: "Win+I", run: () => start.openSettings() });
        }
        if (has("org.prismos.files.desktop")) {
            entries.push({ text: qsTr("Files"), icon: "folder", accessKey: "E", shortcut: "Win+E", run: () => start.launchApp("org.prismos.files.desktop", "") });
        }
        if (has("org.prismos.terminal.desktop")) {
            entries.push({ text: qsTr("Terminal"), icon: "terminal", accessKey: "I", run: () => start.launchApp("org.prismos.terminal.desktop", "") });
        }
        if (entries.length > 0) {
            entries.push({ separator: true });
        }
        // Win+S and Win+R open Start, where typing searches and runs.
        entries.push({ text: qsTr("Search"), icon: "search", accessKey: "S", shortcut: "Win+S", run: () => start.expanded = true });
        entries.push({ text: qsTr("Run"), icon: "menu-run", accessKey: "R", shortcut: "Win+R", run: () => start.expanded = true });
        entries.push({ separator: true });
        const power = [
            { text: qsTr("Sign out"), icon: "sign-out", accessKey: "I", run: () => session.requestLogout(Sessions.SessionManagement.ConfirmationMode.Skip) }
        ];
        if (session.canSuspend) {
            power.push({ text: qsTr("Sleep"), icon: "moon", accessKey: "S", run: () => session.suspend() });
        }
        power.push({ text: start.updateWaiting ? qsTr("Update and shut down") : qsTr("Shut down"), icon: "power", accessKey: "U", run: () => start.shutDown() },
            { text: start.updateWaiting ? qsTr("Update and restart") : qsTr("Restart"), icon: "refresh", accessKey: "R", run: () => start.restart() });
        entries.push({ text: qsTr("Shut down or sign out"), icon: "menu-power", accessKey: "U", submenu: power, submenuWidth: 200 });

        shortcutMenu.showAccessKeys = fromKeyboard;
        shortcutMenu.entries = entries;
        // On a rail at the left or right it opens beside the bar, level
        // with the button, as there is nothing above Start to open into.
        if (PrismOS.TaskbarStyle.vertical) {
            const at = PrismOS.TaskbarStyle.popupPosition(button, shortcutMenu.implicitWidth, shortcutMenu.implicitHeight,
                button.width / 2, button.height / 2);
            shortcutMenu.x = Math.round(at.x);
            shortcutMenu.y = Math.round(at.y);
        } else {
            const scene = button.mapToItem(null, 0, 0);
            shortcutMenu.x = 0;
            shortcutMenu.y = Math.round(-scene.y - 12 - shortcutMenu.implicitHeight);
        }
        if (fromKeyboard && Plasmoid.containment) {
            Plasmoid.containment.status = PlasmaCore.Types.AcceptingInputStatus;
            tookKeyboard = true;
        }
        shortcutMenu.open();
    }

    UI.Menu {
        id: shortcutMenu
        popupType: T.Popup.Window
        minimumWidth: 236
        maximumWidth: 320
        onClosed: {
            if (button.tookKeyboard && Plasmoid.containment) {
                Plasmoid.containment.status = PlasmaCore.Types.PassiveStatus;
            }
            button.tookKeyboard = false;
        }
    }

    // The Taskbar artboard tints the button while Start is open (startBg);
    // hovering gives the same light fill as the app buttons beside it, and
    // holding it down the deeper one the clock and quick settings show.
    Rectangle {
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: button.withSearch ? -button.slot / 2 : 0
        width: Math.round(40 * button.s)
        height: Math.round(40 * button.s)
        radius: 9 * button.s
        border.color: button.launcher.expanded ? "#70ffffff" : "transparent"
        color: button.pressed ? Style.pressed
             : button.launcher.expanded ? (UI.Style.dark ? "#444f86bd" : "#bbffffff")
             : button.containsMouse ? Style.hover
             : UI.Style.surfaceHoverClear
        Behavior on color {
            ColorAnimation { duration: Style.hoverDuration }
        }
    }

    // The press dip the taskbar's app buttons share (LaunchStates artboard):
    // on the press itself the glyph goes down to 0.86 and back to full size,
    // one quick motion in all. Skipped with reduced motion.
    property real logoScale: 1

    onPressedChanged: {
        if (pressed && !UI.Style.reducedMotion) {
            dip.restart();
        }
    }

    SequentialAnimation {
        id: dip
        NumberAnimation { target: button; property: "logoScale"; to: 0.86; duration: Math.round(UI.Style.motionFast / 3); easing: UI.Style.easeOut }
        NumberAnimation { target: button; property: "logoScale"; to: 1; duration: UI.Style.motionFast - Math.round(UI.Style.motionFast / 3); easing: UI.Style.easeOut }
    }

    // Plasma centres the popup on its visual parent. This invisible strip has
    // the button's height but sits at the middle of the screen, so Start rises
    // from the centre of the taskbar as the design shows, wherever the button
    // is in the centred group. With the taskbar aligned left it sits on the
    // button instead, and Start opens above it, as on Windows. On a rail at
    // the left or right it sits on the button too, so Start opens beside the
    // bar level with the button rather than halfway down the screen.
    Item {
        id: screenCentre
        y: 0
        width: 2
        height: button.height

        function recentre(): void {
            if (PrismOS.TaskbarStyle.vertical || launcher.taskbarLeftAligned()) {
                x = (button.width - width) / 2;
                return;
            }
            const origin = button.mapToGlobal(0, 0);
            x = Screen.virtualX + Screen.width / 2 - origin.x - width / 2;
        }
    }

    Component.onCompleted: launcher.popupAnchor = screenCentre

    MouseArea {
        id: find
        visible: button.withSearch
        anchors.right: parent.right
        width: button.slot
        height: parent.height
        hoverEnabled: true
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Search")
        onClicked: {
            button.launcher.expanded = true
            Qt.callLater(function() {
                const page = button.launcher.fullRepresentationItem
                if (page) page.focusSearch()
            })
        }
        Rectangle {
            anchors.centerIn: parent
            radius: 9 * button.s
            width: 40 * button.s
            height: width
            color: find.pressed ? Style.pressed : find.containsMouse ? Style.hover : "transparent"
            Kirigami.Icon {
                anchors.centerIn: parent
                width: 23 * button.s
                height: width
                source: "edit-find-symbolic"
            }
        }
    }

    // Load the bundled vector directly, without the theme icon resolver.
    readonly property bool stillLogo: !Plasmoid.configuration.icon || Plasmoid.configuration.icon === "prismos-start"

    Image {
        visible: button.stillLogo
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: button.withSearch ? -button.slot / 2 : 0
        width: Math.round(32 * button.s)
        height: width
        sourceSize.width: Math.round(width * Screen.devicePixelRatio)
        source: "file:///usr/share/prismos/still-light/start.svg"
        scale: button.logoScale
    }
    Kirigami.Icon {
        visible: !button.stillLogo
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: button.withSearch ? -button.slot / 2 : 0
        width: Math.round(30 * button.s)
        height: width
        roundToIconSize: false
        source: Plasmoid.icon
        scale: button.logoScale
    }
}
