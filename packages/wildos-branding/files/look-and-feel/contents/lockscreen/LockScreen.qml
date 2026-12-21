import QtQuick
import QtCore as Core
import "file:///usr/share/plasma/wallpapers/org.kde.image/contents/ui/PrismScene.js" as Prism

// Root of the Wild OS lock screen. kscreenlocker_greet reads and connects the
// properties and signals below by name, so they must stay on the root item.
Item {
    id: root
    Core.Settings { id: solar; location: "file:///run/prism-idle/sun.ini" }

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

    // Match SDDM without reading weather or contacting the network while locked.
    Image {
        id: sky
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        property string period: Prism.period(solar)
        source: Prism.image(period)
        Timer {
            interval: 60000
            repeat: true
            running: true
            onTriggered: sky.period = Prism.period(solar)
        }
    }

    LockScreenUi {
        lockRoot: root
        scene: sky
        anchors.fill: parent
    }
}
