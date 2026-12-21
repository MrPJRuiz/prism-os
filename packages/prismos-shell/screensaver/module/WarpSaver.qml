import QtQuick
import PrismOS.UI as UI

// Warp: the Overclock theme's wallpaper set in motion.
SaverBase {
    id: saver

    ShaderEffect {
        anchors.fill: parent
        property size size: Qt.size(width, height)
        property real time: saver.time * saver.speed
        property real hue: saver.option("colour", "rainbow") === "theme" ? Math.max(UI.Style.systemAccent.hslHue, 0) * 360 : -1
        fragmentShader: "qrc:/qt/qml/PrismOS/ScreenSavers/shaders/warp.frag.qsb"
    }
}
