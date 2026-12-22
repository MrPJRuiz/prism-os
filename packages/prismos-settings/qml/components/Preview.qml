import QtQuick
import PrismOS.Settings
import PrismOS.UI as UI

// The desktop preview from Personalisation, or with lockScreen set, the
// lock screen: the picture with the clock and date over it.
DesktopPreview {
    id: preview

    property bool lockScreen: false

    sketch: !lockScreen

    property var lockOptions: null
    Loader {
        active: preview.lockScreen
        enabled: false
        anchors.centerIn: parent
        scale: Math.min(preview.width / 1440, preview.height / 900)
        source: "file:///usr/share/prismos/lock-ui/LockPreview.qml"
        onLoaded: {
            item.options = Qt.binding(() => preview.lockOptions);
            item.userName = System.userName;
        }
    }
}
