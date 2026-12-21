import QtQuick

// Plymouth leaves its final frame on screen until KWin takes over. Match
// the same artboard and scale steps, then fade when the next screen is ready.
Item {
    id: handoff

    property url marker: "file:///run/prismos/boot-handoff-greeter.png"
    property Item input
    property Item secondInput
    property bool ready: true
    property bool reducedMotion: false
    readonly property bool active: markerImage.status === Image.Ready && !done
    readonly property real stageOpacity: 1 - opacity
    readonly property real uiOpacity: stageOpacity
    readonly property real clockShift: 0
    property bool done: false
    signal finished()

    visible: active
    // Composite the art with its black backing before fading. Otherwise
    // overlapping opaque sprite rectangles show through on the desktop.
    layer.enabled: active && fade > 0
    opacity: active ? 1 - fade : 0
    property real fade: 0
    readonly property string assets: "file:///usr/share/plymouth/themes/prismos/"
    readonly property real scaleFactor: {
        const dpr = Screen.devicePixelRatio || 1;
        const want = Math.min(width / 1200, height / 900) * dpr;
        const steps = [0.8, 1, 1.2, 1.6, 2, 2.4];
        return steps.reduce((a, b) => Math.abs(b - want) < Math.abs(a - want) ? b : a) / dpr;
    }
    Image {
        id: markerImage
        visible: false
        cache: false
        source: handoff.marker
    }
    Rectangle { anchors.fill: parent; color: "black" }
    Item {
        anchors.centerIn: parent
        scale: handoff.scaleFactor
        Image {
            x: -250; y: -375
            width: 500; height: 650
            source: handoff.active ? handoff.assets + "greeting.png" : ""
        }
        Image {
            x: 140; y: -290
            width: 100; height: 70
            source: handoff.active ? handoff.assets + "wave-" + handoff.frame + ".png" : ""
        }
        Image {
            x: -170; y: 295
            width: 340; height: 4
            source: handoff.active ? handoff.assets + "light.png" : ""
        }
    }

    property int frame: 12
    FrameAnimation {
        running: handoff.active && !handoff.reducedMotion
        onTriggered: {
            const phase = elapsedTime % 7;
            const strength = Math.max(0, Math.min(1, (phase - 0.55) / 0.45, (3.25 - phase) / 0.65));
            handoff.frame = Math.round(12 - strength * (5 + 7 * Math.sin((phase - 0.64) * 8.42 - 0.55)));
        }
    }

    function finish() {
        if (active && !finishAnimation.running)
            finishAnimation.start();
    }
    onActiveChanged: if (active && ready) Qt.callLater(finish)
    onReadyChanged: if (ready) finish()
    Component.onCompleted: if (ready) Qt.callLater(finish)
    NumberAnimation {
        id: finishAnimation
        target: handoff
        property: "fade"
        to: 1
        duration: handoff.reducedMotion ? 180 : 550
        easing.type: Easing.InOutQuad
        onFinished: {
            handoff.done = true;
            handoff.finished();
        }
    }
    MouseArea {
        anchors.fill: parent
        onPressed: mouse => {
            handoff.finish();
            mouse.accepted = false;
        }
    }
    Connections {
        target: handoff.input
        ignoreUnknownSignals: true
        function onTextChanged() { handoff.finish(); }
        function onSubmitted() { handoff.finish(); }
    }
    Connections {
        target: handoff.secondInput
        ignoreUnknownSignals: true
        function onTextChanged() { handoff.finish(); }
        function onSubmitted() { handoff.finish(); }
    }
}
