import QtQuick
import QtQuick.Templates as T
import PrismOS.UI as UI

// The rounded glass pill with the round accent arrow (Lock.dc). Used for the
// password and, when the user list is hidden, for the username too. It is a
// sign-in control of its own rather than a UI.TextField because it sits on
// the photograph; its colours are the shared tokens. While `busy` the arrow
// turns into a spinner and typing waits. Once something is typed an eye
// shows it for as long as the eye is held down, as on Windows; nothing can
// be copied or selected with the pointer meanwhile, and it never takes
// paste.
FocusScope {
    id: pill
    property bool light: false

    property Item backdrop: null
    property alias field: field
    property alias text: field.text
    property string placeholder: qsTr("Password")
    property bool secret: true
    // A PIN: digits only, and the number pad on an on-screen keyboard.
    property bool digits: false
    property bool showSubmit: true
    property bool busy: false
    property string submitLabel: qsTr("Sign in")

    // The password is readable only while the eye is held.
    readonly property bool revealing: reveal.visible && reveal.pressed

    signal submitted()

    implicitWidth: 300
    implicitHeight: 46
    opacity: enabled || busy ? 1 : 0.5

    // With reduced motion the pill stays still; the notice under it says
    // what went wrong.
    function shake() {
        if (!UI.Style.reducedMotion) {
            shakeAnimation.restart();
        }
    }

    transform: Translate { id: nudge }

    // Each swing smaller and quicker than the last, the whole shake one slow
    // motion long, so it keeps pace with KDE's animation speed.
    SequentialAnimation {
        id: shakeAnimation
        readonly property int whole: UI.Style.motionSlow
        NumberAnimation { target: nudge; property: "x"; to: -7; duration: Math.round(shakeAnimation.whole * 0.18); easing: UI.Style.easeOut }
        NumberAnimation { target: nudge; property: "x"; to: 6; duration: Math.round(shakeAnimation.whole * 0.25); easing: UI.Style.easeOut }
        NumberAnimation { target: nudge; property: "x"; to: -4; duration: Math.round(shakeAnimation.whole * 0.22); easing: UI.Style.easeOut }
        NumberAnimation { target: nudge; property: "x"; to: 2; duration: Math.round(shakeAnimation.whole * 0.19); easing: UI.Style.easeOut }
        NumberAnimation { target: nudge; property: "x"; to: 0; duration: Math.round(shakeAnimation.whole * 0.16); easing: UI.Style.easeOut }
    }

    Glass {
        anchors.fill: parent
        backdrop: pill.backdrop
        tint: pill.light ? "#64ffffff" : "#76060b20"
        borderColor: field.activeFocus && !pill.busy ? "#a7f5ff" : UI.Style.borderOnWallpaperField
        radius: height / 2
        blurRadius: 30
    }

    UI.Icon {
        visible: false
        anchors.left: parent.left
        anchors.leftMargin: 20
        anchors.verticalCenter: parent.verticalCenter
        name: "lock"
        size: 18
        color: (pill.light ? "#242439" : UI.Style.inkOnWallpaperMuted)
    }

    T.TextField {
        id: field

        anchors.left: parent.left
        anchors.leftMargin: pill.secret ? 50 : 18
        anchors.right: reveal.visible ? reveal.left : submit.visible ? submit.left : parent.right
        anchors.rightMargin: reveal.visible ? 4 : submit.visible ? 8 : 18
        anchors.verticalCenter: parent.verticalCenter
        height: 40
        focus: true
        readOnly: pill.busy
        padding: 0
        background: null
        color: pill.light ? "#151629" : UI.Style.inkOnWallpaper
        selectionColor: UI.Style.accentBorderStrong
        selectedTextColor: UI.Style.inkOnWallpaper
        font.family: UI.Style.fontFamily
        font.pixelSize: UI.Style.px(17)
        font.letterSpacing: pill.secret && !pill.revealing && text.length > 0 ? 1.5 : 0
        echoMode: pill.secret && !pill.revealing ? TextInput.Password : TextInput.Normal
        passwordCharacter: "•"
        UI.NoPaste { enabled: pill.secret }
        placeholderText: pill.placeholder
        placeholderTextColor: (pill.light ? "#242439" : UI.Style.inkOnWallpaperMuted)
        inputMethodHints: (pill.digits ? Qt.ImhDigitsOnly : 0)
            | (pill.secret ? (Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText)
                           : (Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText))
        validator: pill.digits ? pinDigits : null
        maximumLength: pill.digits ? 12 : 32767

        RegularExpressionValidator {
            id: pinDigits
            regularExpression: /[0-9]*/
        }
        verticalAlignment: TextInput.AlignVCenter
        Accessible.name: pill.placeholder

        // T.TextField draws no placeholder of its own.
        Text {
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            visible: field.text.length === 0 && field.preeditText.length === 0
            text: field.placeholderText
            color: field.placeholderTextColor
            font.family: UI.Style.fontFamily
            font.letterSpacing: UI.Style.tracking(field.font.pixelSize)
            font.pixelSize: field.font.pixelSize
            elide: Text.ElideRight
        }

        onAccepted: if (!pill.busy) pill.submitted()

        // A password shown as text could otherwise be copied or cut.
        Keys.onPressed: event => {
            if (pill.revealing && (event.matches(StandardKey.Copy) || event.matches(StandardKey.Cut))) {
                event.accepted = true;
            }
        }
    }

    // A click in shown text would put a selection where a middle click
    // pastes from, so the field takes no pointer while the eye is held.
    MouseArea {
        anchors.fill: field
        visible: pill.revealing
        acceptedButtons: Qt.AllButtons
    }

    T.AbstractButton {
        id: reveal

        visible: pill.secret && !pill.busy && field.text.length > 0
        anchors.right: submit.visible ? submit.left : parent.right
        anchors.rightMargin: submit.visible ? 4 : 8
        anchors.verticalCenter: parent.verticalCenter
        width: 30
        height: 30
        hoverEnabled: true
        // Typing stays in the field, and only a held pointer shows it.
        focusPolicy: Qt.NoFocus
        Accessible.name: qsTr("Show password")
        Accessible.role: Accessible.Button

        background: Rectangle {
            radius: height / 2
            color: reveal.down ? UI.Style.glassOnWallpaperPressed : reveal.hovered ? UI.Style.glassOnWallpaperHover : "transparent"
            Behavior on color { ColorAnimation { duration: UI.Style.quickDuration } }
        }

        contentItem: Item {
            UI.Icon {
                anchors.centerIn: parent
                name: "eye"
                size: 16
                color: (pill.light ? "#242439" : UI.Style.inkOnWallpaperMuted)
            }
        }
    }

    T.AbstractButton {
        id: submit

        visible: pill.showSubmit
        anchors.right: parent.right
        anchors.rightMargin: (pill.height - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(44, pill.height - 10)
        height: width
        enabled: !pill.busy
        hoverEnabled: true
        focusPolicy: Qt.TabFocus
        Accessible.name: pill.busy ? qsTr("Signing in") : pill.submitLabel
        Accessible.role: Accessible.Button

        background: Rectangle {
            radius: height / 2
            color: pill.light ? "#1b1c33" : submit.down ? "#74c9db" : submit.hovered ? "#d5fbff" : "#a7f5ff"
            Behavior on color { ColorAnimation { duration: UI.Style.quickDuration } }

            UI.FocusRing {
                visible: submit.visualFocus
                targetRadius: parent.radius
            }
        }

        contentItem: Item {
            UI.Icon {
                anchors.centerIn: parent
                visible: !pill.busy
                name: "arrow"
                size: 16
                strokeWidth: 2.4
                color: pill.light ? "white" : "#09132c"
                rotation: Qt.application.layoutDirection === Qt.RightToLeft ? 180 : 0
            }

            UI.Spinner {
                anchors.centerIn: parent
                visible: pill.busy
                size: 16
                color: pill.light ? "white" : "#09132c"
            }
        }

        onClicked: pill.submitted()
    }
}
