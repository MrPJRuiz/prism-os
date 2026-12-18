import QtQuick

// Continue the Plymouth mascot until the greeter or desktop is ready.
Item {
    id: handoff

    property url marker: "file:///run/wildos/boot-handoff-greeter.png"
    property url unlockedMarker: "file:///run/wildos/boot-handoff-unlocked.png"
    // The screen's size in real pixels, written by boot-handoff as an empty
    // SVG of that size.
    property url panelMarker: "file:///run/wildos/boot-handoff-panel.svg"
    property url photoSource
    // Kept for the screens that pass them; the photo here is always its own.
    property Item photoItem: null
    // Vertical focus of the cover-cropped photo: 0.45 on the sign-in screen,
    // 0.5 where the desktop wallpaper takes over.
    property real photoFocus: 0.45
    // Fades with the sign-in controls, so the photo ends as the lock screen.
    property bool scrim: true
    // Typing into these skips to the end.
    property Item input
    property Item secondInput
    // Reveal the live desktop after Plasma finishes drawing.
    property bool live: false
    // When the finish may start. The sign-in screen is ready as soon as it
    // shows; the session splash waits for the desktop.
    property bool ready: true
    // Hold a single frame when reduced motion is enabled.
    property bool reducedMotion: false
    // Ends as the flight lands instead of after the sign-in screen's clock
    // fades in: the desktop has no clock to wait for.
    property bool endOnLanding: false
    // The photo is only needed once the finish starts, which on the session
    // splash is never at once.
    property bool photoLater: false

    readonly property bool active: markerImage.status === Image.Ready && !done
    readonly property bool afterUnlock: unlockedImage.status === Image.Ready

    readonly property var k: ({
        background: "#000000", cover: 0.3, zoom: [0.3, 0.8],
        photo: [0.3, 0.9], clock: [0.62, 0.92]
    })

    // For the screen beneath: the clock appears as the flight ends, the
    // sign-in controls with it.
    readonly property real arrived: active ? Math.max(skip, f < 0 ? 0 : between(f, k.clock)) : 1
    readonly property real stageOpacity: arrived
    readonly property real clockShift: active ? Math.round(16 * (1 - arrived)) : 0
    readonly property real uiOpacity: arrived

    signal finished()

    function finish() {
        if (!active || skipping.running)
            return;
        skipping.start();
    }

    property real w: 0
    readonly property int frameIndex: reducedMotion ? 0 : Math.floor(Math.max(0, w) * 15) % 60
    property real f: -1
    property real skip: 0
    property bool done: false
    // Decode the photo at the size it is shown, grown 1.18 times at most,
    // rather than at its full 4K: decoding it twice at full size held up the
    // first frame. Wild OS photos are 16:9.
    readonly property int photoDecodeWidth: Math.ceil(1.18 * Math.max(screenW, screenH * 16 / 9))
    readonly property string assets: "file:///usr/share/plymouth/themes/wildos/"

    // CSS cubic-bezier, solved as wildos.script does; (.4,0,.2,1) is the
    // design's timing for every keyframe without its own.
    function bezier(u, x1, y1, x2, y2) {
        if (u <= 0)
            return 0;
        if (u >= 1)
            return 1;
        let lo = 0, hi = 1;
        for (let n = 0; n < 24; n++) {
            const m = (lo + hi) / 2;
            const x = 3 * (1 - m) * (1 - m) * m * x1 + 3 * (1 - m) * m * m * x2 + m * m * m;
            if (x < u)
                lo = m;
            else
                hi = m;
        }
        const m = (lo + hi) / 2;
        return 3 * (1 - m) * (1 - m) * m * y1 + 3 * (1 - m) * m * m * y2 + m * m * m;
    }
    function ease(u) {
        return bezier(u, 0.4, 0, 0.2, 1);
    }
    function segment(t, t0, t1) {
        return ease((t - t0) / (t1 - t0));
    }
    function between(t, span) {
        return segment(t, span[0], span[1]);
    }
    // 0 before the finish, then from 0 to 1 over the span.
    function fin(span) {
        return f < 0 ? 0 : between(f, span);
    }

    // Plymouth's scale choice and rounding, in device pixels.
    // Real pixels per scene unit. Qt's Screen.devicePixelRatio is the
    // desktop's scaling rounded up to a whole number (3 at 225%), which drew
    // the mascot at three quarters of Plymouth's size; the screen's real width
    // over this item's gives the exact factor.
    readonly property real dpr: panelImage.status === Image.Ready && panelImage.implicitWidth > 0 && width > 0
        ? panelImage.implicitWidth / width
        : (Screen.devicePixelRatio > 0 ? Screen.devicePixelRatio : 1)
    readonly property int screenW: Math.round(width * dpr)
    readonly property int screenH: Math.round(height * dpr)
    readonly property var scales: [0.8, 1.0, 1.2, 1.6, 2.0, 2.4]
    readonly property real s: {
        let want = screenH / 900;
        if (screenW < 1200 * want)
            want = screenW / 1200;
        let pick = 0;
        for (let i = 1; i < scales.length; i++) {
            if (Math.abs(scales[i] - want) < Math.abs(scales[pick] - want))
                pick = i;
        }
        return scales[pick];
    }
    readonly property string folder: "s" + String(Math.round(s * 100)).padStart(3, "0") + "/"
    readonly property string dir: assets + folder
    readonly property int cx: Math.trunc(screenW / 2)
    readonly property int cy: Math.trunc(screenH / 2)
    function px(v) {
        return v < 0 ? -Math.trunc(-v * s + 0.5) : Math.trunc(v * s + 0.5);
    }
    visible: active || skipping.running
    opacity: 1 - skip

    Image {
        id: markerImage
        visible: false
        asynchronous: false
        cache: false
        source: handoff.marker
    }

    Image {
        id: panelImage
        visible: false
        asynchronous: false
        cache: false
        source: handoff.panelMarker
    }

    Image {
        id: unlockedImage
        visible: false
        asynchronous: false
        cache: false
        source: handoff.unlockedMarker
    }

    Rectangle {
        anchors.fill: parent
        color: handoff.k.background
        opacity: 1 - handoff.fin([0.3, 0.8])
    }

    Item {
        id: photoLayer
        anchors.fill: parent
        visible: handoff.f >= handoff.k.cover && opacity > 0
        opacity: handoff.live ? 0 : handoff.fin([0.3, 0.8])
        Image {
            id: photo

            readonly property real coverScale: implicitWidth > 0
                ? Math.max(photoLayer.width / implicitWidth, photoLayer.height / implicitHeight) : 1
            readonly property real grow: 1.18 - 0.18 * handoff.bezier(
                (handoff.f - handoff.k.photo[0]) / (handoff.k.photo[1] - handoff.k.photo[0]), 0.3, 0, 0.2, 1)

            // Framed as the sign-in screen frames the wallpaper, so the last
            // frame here is the first frame there.
            width: implicitWidth * coverScale
            height: implicitHeight * coverScale
            x: (photoLayer.width - width) / 2
            y: (photoLayer.height - height) * handoff.photoFocus
            source: handoff.active ? handoff.photoSource : ""
            sourceSize.width: handoff.photoDecodeWidth
            // The sign-in screen loads it before its first frame, as it
            // finishes at once; until then KWin still shows the handover
            // picture. The session splash loads it while the wait runs, so
            // its first frame comes sooner. Cached, so the screen around this
            // shares the one decode.
            asynchronous: handoff.photoLater
            cache: true
            smooth: true
            mipmap: true
            transform: Scale {
                origin.x: photoLayer.width / 2 - photo.x
                origin.y: photoLayer.height * (handoff.afterUnlock ? 440 / 900 : 340 / 900) - photo.y
                xScale: photo.grow
                yScale: photo.grow
            }
        }

        Rectangle {
            anchors.fill: parent
            visible: handoff.scrim
            color: Qt.rgba(15 / 255, 17 / 255, 21 / 255, 0.22 * handoff.uiOpacity)
        }
    }

    component Placed: Image {
        property real ax
        property real ay
        asynchronous: false
        smooth: false
        x: (handoff.cx + handoff.px(ax)) / handoff.dpr
        y: (handoff.cy + handoff.px(ay)) / handoff.dpr
        width: implicitWidth / handoff.dpr
        height: implicitHeight / handoff.dpr
    }

    Placed {
        source: handoff.active ? handoff.dir + "mascot-" + String(handoff.frameIndex).padStart(2, "0") + ".png" : ""
        ax: -200
        ay: -218
        opacity: 1 - handoff.fin([0, 0.3])
        cache: false
    }
    Placed {
        source: handoff.active ? handoff.dir + "word.png" : ""
        ax: -150
        ay: 80
        opacity: 1 - handoff.fin([0, 0.3])
    }
    Placed {
        source: handoff.active ? handoff.dir + "status-i.png" : ""
        ax: -100
        ay: 135
        opacity: 0.75 * (1 - handoff.fin([0, 0.3]))
    }

    MouseArea {
        anchors.fill: parent
        enabled: handoff.active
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

    Connections {
        target: photo
        function onStatusChanged() {
            if (photo.status === Image.Error)
                handoff.finish();
        }
    }

    // Driven by the wall clock rather than the animation timer, which steps
    // once per frame and runs slow when software rendering drops frames.
    property real startedAt: -1
    property real finishAt: -1

    function tick() {
        const now = Date.now();
        w = (now - startedAt) / 1000;
        if (finishAt < 0 && ready) {
            // With Reduce motion the logo simply fades out.
            if (reducedMotion) {
                finish();
                return;
            }
            finishAt = now;
        }
        if (finishAt < 0)
            return;
        const end = endOnLanding ? k.zoom[1] : k.clock[1] + 0.1;
        f = Math.min(end, (now - finishAt) / 1000);
        if (f >= end) {
            done = true;
            finished();
        }
    }

    FrameAnimation {
        running: handoff.active && handoff.startedAt >= 0 && !skipping.running
        onTriggered: handoff.tick()
    }

    NumberAnimation {
        id: skipping
        target: handoff
        property: "skip"
        to: 1
        duration: handoff.reducedMotion ? 400 : 250
        easing.type: Easing.BezierSpline; easing.bezierCurve: [0.22, 1, 0.3, 1, 1, 1]
        onFinished: {
            handoff.done = true;
            handoff.finished();
        }
    }

    // The clock starts with the first frame on screen, not when the scene is
    // built.
    Connections {
        target: handoff.Window.window
        enabled: handoff.active && handoff.startedAt < 0
        function onFrameSwapped() {
            handoff.startedAt = Date.now();
        }
    }
}
