import QtQuick

// Plymouth leaves its final frame on screen until KWin takes over. Match
// the same centered 16:9 artboard, then fade when the next screen is ready.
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
    Image {
        id: markerImage
        visible: false
        cache: false
        source: handoff.marker
    }
    Rectangle { anchors.fill: parent; color: "black" }
    Image {
        anchors.fill: parent
        fillMode: Image.PreserveAspectFit
        source: handoff.active ? handoff.assets + "v5/handoff.png" : ""
    }

    // Keep the V5 highlight moving as the greeter paints its first frames.
    // The transition runs alongside login and accepts input immediately.
    Item {
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height * 16 / 9)
        height: width * 9 / 16
        visible: handoff.active && !handoff.reducedMotion
        Image {
            id: flare
            property real position: 0
            x: parent.width * (350 + 155 * position) / 960
            y: parent.height * (356 - 18.45 * position) / 540
            width: parent.width / 8
            height: width / 2
            opacity: Math.sin(Math.PI * position)
            source: handoff.active ? handoff.assets + "v5/flare.png" : ""
            NumberAnimation on position {
                running: handoff.active && !handoff.reducedMotion
                from: 0
                to: 1
                duration: 720
            }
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
        duration: handoff.reducedMotion ? 180 : 720
        easing.type: Easing.InCubic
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
