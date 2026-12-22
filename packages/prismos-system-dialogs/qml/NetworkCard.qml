import QtQuick
import QtQuick.Layouts
import PrismOS.UI as UI

// "Is this your home, work or a public network?", the first time this PC
// is on a network nobody has chosen for (NetworkQuestion). One click
// answers; Home and Work then ask for the password, as they do in
// Settings, and Public, which only shuts things out, does not. Not now
// leaves the network treated as public.
PromptCard {
    id: card

    property string networkName
    property string busy
    property string error

    signal chosen(string kind)
    signal closed()

    width: 480
    title: kinds.question
    text: (error.length > 0 ? error + " " : "")
        + qsTr("You're connected to %1. Your answer decides what the other devices on it can see and reach.").arg(networkName)

    picture: Rectangle {
        width: 40
        height: 40
        radius: 20
        color: UI.Style.accentSoft

        UI.Icon {
            anchors.centerIn: parent
            name: "globe"
            size: 20
            color: UI.Style.accentText
        }
    }

    extra: [
        UI.NetworkKinds {
            id: kinds
            Layout.fillWidth: true
            Layout.topMargin: 6
            busy: card.busy
            onPicked: kind => card.chosen(kind)
        },
        UI.Label {
            Layout.fillWidth: true
            Layout.topMargin: 4
            text: card.busy === "home" || card.busy === "work" ? qsTr("Waiting for your password")
                : qsTr("If you don't choose, it's treated as public. You can change this later in Settings > Privacy and security > Firewall.")
            size: 12
            color: UI.Style.inkMuted
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
    ]

    buttons: [
        UI.Button {
            id: laterButton
            text: qsTr("Not now")
            enabled: card.busy.length === 0
            onClicked: card.closed()
        }
    ]

    Keys.onEscapePressed: {
        if (card.busy.length === 0) {
            card.closed();
        }
    }
    // Enter is the safe choice, as nobody asked for this card to appear.
    function takeFocus() {
        laterButton.forceActiveFocus();
    }
}
