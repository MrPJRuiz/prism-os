import QtQuick
import QtCore as Core
import "file:///usr/share/plasma/wallpapers/org.kde.image/contents/ui/PrismScene.js" as Prism

// Root of the Prism OS lock screen. kscreenlocker_greet reads and connects the
// properties and signals below by name, so they must stay on the root item.
Item {
    id: root
    Core.Settings { id: solar; location: "file:///run/prism-idle/sun.ini" }
    // QSettings reads the first section of KConfig's nested Greeter group.
    Core.Settings {
        id: lockSettings
        location: Core.StandardPaths.writableLocation(Core.StandardPaths.ConfigLocation) + "/kscreenlockerrc"
        category: "Greeter"
    }

    property bool debug: false
    property string notification
    signal clearPassword()
    signal notificationRepeated()

    property bool viewVisible: false
    property bool suspendToRamSupported: false
    property bool suspendToDiskSupported: false

    signal suspendToDisk()
    signal suspendToRam()

    LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    implicitWidth: 800
    implicitHeight: 600

    // Keep the wallpaper local and independent of weather availability.
    Image {
        id: sky
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        horizontalAlignment: fixedPicture ? Image.AlignHCenter : Image.AlignRight
        property string period: Prism.period(solar)
        readonly property string chosen: String(lockSettings.value("Image", ""))
        readonly property bool fixedPicture: chosen.startsWith("file:///")
            && !chosen.startsWith("file:///usr/share/wallpapers/PrismOS/")
        source: fixedPicture ? chosen : Prism.image(period)
        Timer {
            interval: 60000
            repeat: true
            running: !sky.fixedPicture
            onTriggered: sky.period = Prism.period(solar)
        }
    }

    LockScreenUi {
        lockRoot: root
        scene: sky
        anchors.fill: parent
    }
}
