import QtQuick
import WildOS.UI

// Register only while an automatic wallpaper or its preview is visible.
QtObject {
    required property bool active
    property bool registered: false

    function update(enabled: bool) {
        if (registered === enabled) return;
        registered = enabled;
        Daylight.clients += enabled ? 1 : -1;
    }

    onActiveChanged: update(active)
    Component.onCompleted: update(active)
    Component.onDestruction: update(false)
}
