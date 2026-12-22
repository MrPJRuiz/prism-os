import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import PrismOS.Remote
import PrismOS.UI as UI

// A Remote Desktop connection on its way in: the certificate questions
// (RemoteCheck.dc and its changed twin), the sign-in (RemoteSignIn.dc),
// then its own window, one per monitor with all monitors.
Item {
    id: connector

    property var current: null
    // The desktop windows open now, and the questions, for the screen test.
    property var windows: []
    readonly property alias firstDialog: firstDialog
    readonly property alias changedDialog: changedDialog
    readonly property alias signInDialog: signIn

    signal notice(string text)

    anchors.fill: parent

    function start(h, display) {
        Desktops.start(h, display || "", Screen.name);
    }

    Connections {
        target: Desktops
        function onStarted(d) {
            connector.attach(d);
        }
    }

    // Windows mode's desktop starts without the home window; a question
    // brings it up.
    function surface() {
        if (App.desktopOnly && Window.window && !Window.window.visible) {
            Window.window.show();
        }
    }

    function attach(d) {
        current = d;
        d.certificateNeeded.connect((info, changed) => {
            connector.surface();
            if (changed) {
                changedDialog.desktop = d;
                changedDialog.askCertificate({ name: d.name }, { fingerprint: info.fingerprint,
                    previous: [{ fingerprint: info.previousFingerprint || "", seen: "" }] });
            } else {
                firstDialog.desktop = d;
                firstDialog.askCertificate({ name: d.name }, info);
            }
        });
        d.credentialsNeeded.connect((user, reason) => {
            connector.surface();
            signIn.ask(d, user, reason);
        });
        d.retryWanted.connect(user => {
            connector.surface();
            signIn.ask(d, user, "wrong");
        });
        d.opened.connect(() => {
            if (current === d) {
                current = null;
            }
            connector.openWindows(d);
        });
        d.displayChanged.connect(() => connector.leaveOtherMonitors(d));
        d.stateChanged.connect(() => {
            if (d.state === "ended" && !d.everConnected) {
                if (current === d) {
                    current = null;
                }
                if (d.endTitle.length > 0) {
                    connector.surface();
                    problem.show(d.endTitle, d.endText);
                }
            }
        });
    }

    // One window, or one per screen, each showing its part of the desktop.
    function openWindows(d) {
        const screens = Qt.application.screens;
        const size = d.windowSize(d.screen);
        if (d.multiMonitor) {
            // Each screen shows the part of the desktop the engine gave it.
            const layout = d.monitors;
            for (let i = 0; i < layout.length; ++i) {
                const s = screens.find(x => x.name === layout[i].screen);
                if (!s) {
                    continue;
                }
                windows.push(windowComponent.createObject(null, { desktop: d, screen: s, targetScreen: s.name, width: size.width, height: size.height, sourceRect: layout[i].rect, primary: i === 0 }));
            }
        } else if (d.display === "window") {
            windows.push(windowComponent.createObject(null, { desktop: d, width: size.width, height: size.height }));
        } else {
            const s = screens.find(x => x.name === d.screen) || screens[0];
            windows.push(windowComponent.createObject(null, { desktop: d, screen: s, targetScreen: screens.length > 1 ? s.name : "", width: size.width, height: size.height }));
        }
    }

    // From all monitors to a window or one monitor: the first window has the
    // whole desktop, and the others go without ending the session.
    function leaveOtherMonitors(d) {
        const open = windows.filter(w => w && w.desktop === d);
        if (d.multiMonitor || open.length < 2) {
            return;
        }
        for (const w of open) {
            if (w.primary) {
                w.sourceRect = Qt.rect(0, 0, 0, 0);
            } else {
                w.hide();
                w.destroy();
            }
        }
        windows = windows.filter(w => open.indexOf(w) < 0 || w.primary);
        if (!d.canResize()) {
            // It can't change its layout while connected.
            open.find(w => w.primary).reconnect();
        }
    }

    Component {
        id: windowComponent
        DesktopWindow {}
    }

    // Connecting, before any question or window.
    Rectangle {
        visible: connector.current !== null && connector.current.state === "connecting"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        width: connectingRow.implicitWidth + 32
        height: 52
        radius: UI.Style.radiusMd
        color: UI.Style.glassMenu
        border.width: 1
        border.color: UI.Style.borderMenu
        z: 50
        RowLayout {
            id: connectingRow
            anchors.centerIn: parent
            spacing: 12
            UI.Spinner {
                size: 18
                running: parent.visible
            }
            UI.Label {
                text: connector.current ? qsTr("Connecting to %1…").arg(connector.current.name) : ""
                size: 14
            }
            UI.Button {
                size: "small"
                text: qsTr("Cancel")
                onClicked: connector.current.disconnectNow()
            }
        }
    }

    HostKeyDialog {
        id: firstDialog
        property var desktop
        onAccepted: (h, result) => desktop.answerCertificate(true, result.remember)
        onDeclined: desktop.answerCertificate(false, false)
    }
    HostChangedDialog {
        id: changedDialog
        property var desktop
        onRebuilt: desktop.answerCertificate(true, true)
        onRefused: desktop.answerCertificate(false, false)
    }
    SignInDialog {
        id: signIn
    }
    UI.Dialog {
        id: problem
        function show(heading, body) {
            title = heading;
            text = body;
            open();
        }
        buttons: [
            UI.Button {
                kind: "primary"
                text: qsTr("OK")
                onClicked: problem.close()
            }
        ]
    }
}
