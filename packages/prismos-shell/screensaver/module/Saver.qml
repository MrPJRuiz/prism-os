import QtQuick
import PrismOS.ScreenSavers

// One saver, chosen by id, with its choices from Settings and a clock that
// ticks at the given rate while running is set. Used by the screen saver on
// each screen and by the previews in Settings.
Item {
    id: host

    property string saver: ScreenSaverSettings.saver
    property bool running: true
    // Frames per second for drawn effects. Video uses its own clock.
    property real fps: 30
    property bool small: false
    // Start drawn effects part way in so the first frame shows movement.
    property real startAt: 6
    readonly property alias time: clock.time

    QtObject {
        id: clock
        property real time: host.startAt
        property double last: 0
    }

    Timer {
        interval: Math.round(1000 / Math.max(1, host.fps))
        running: host.running && host.visible && host.saver !== "prism"
        repeat: true
        onRunningChanged: clock.last = Date.now()
        onTriggered: {
            const now = Date.now();
            // A late frame moves on by the time that passed, but never by
            // more than a quarter second, so a pause does not jump.
            clock.time += Math.min(0.25, (now - clock.last) / 1000);
            clock.last = now;
        }
    }

    Loader {
        anchors.fill: parent
        source: Savers.find(host.saver).file
        onLoaded: {
            item.time = Qt.binding(() => clock.time);
            item.small = Qt.binding(() => host.small);
            item.playing = Qt.binding(() => host.running && host.visible);
            item.options = Qt.binding(() => (ScreenSaverSettings.revision, ScreenSaverSettings.options(host.saver)));
        }
    }
}
