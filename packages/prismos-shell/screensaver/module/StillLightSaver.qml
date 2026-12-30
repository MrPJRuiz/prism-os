import QtQuick
import QtCore as Core
import "file:///usr/share/plasma/wallpapers/org.kde.image/contents/ui/PrismScene.js" as Scene

SaverBase {
    id: screen
    clip: true
    Core.Settings { id: solar; location: "file:///run/prism-idle/sun.ini" }
    readonly property var phases: ["dawn", "day", "sunset", "night"]
    readonly property int first: phases.indexOf(Scene.period(solar))
    readonly property real cycle: first + time * speed / 36
    Rectangle { anchors.fill: parent; color: "#080f24" }
    // Two alternating layers keep decoding off the animation path.
    Repeater {
        model: 2
        Image {
            required property int index
            readonly property int frame: Math.floor((screen.cycle + 1 - index) / 2) * 2 + index
            anchors.fill: parent
            horizontalAlignment: Image.AlignRight
            fillMode: Image.PreserveAspectCrop
            source: Scene.image(screen.phases[frame % 4])
            sourceSize.width: screen.small ? 512 : Math.min(3840, Math.ceil(Math.max(screen.width, screen.height * 16/9) * Screen.devicePixelRatio * 1.12))
            asynchronous: true
            cache: false
            z: frame
            opacity: Math.min(1, Math.max(0, (screen.cycle - frame + 0.25) * 4))
            transformOrigin: Item.Right
            scale: 1.06 + 0.055 * Math.sin(screen.cycle * Math.PI)
        }
    }
}
