import QtQuick
import "file:///usr/share/plasma/wallpapers/org.kde.image/contents/ui/PrismScene.js" as Prism

// Root of the Wild OS lock screen. kscreenlocker_greet reads and connects the
// properties and signals below by name, so they must stay on the root item.
Item {
    id: root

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
        property string period: Prism.period(new Date().getHours())
        source: "file:///usr/share/wallpapers/PrismCity/" + period + "-clear-4K.png"
        Timer {
            interval: 60000
            repeat: true
            running: true
            onTriggered: sky.period = Prism.period(new Date().getHours())
        }
    }

    LockScreenUi {
        lockRoot: root
        scene: sky
        anchors.fill: parent
    }
}
