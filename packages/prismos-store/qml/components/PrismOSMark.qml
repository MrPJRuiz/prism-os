import QtQuick
import QtQuick.Shapes
import PrismOS.UI as UI

// Prism OS mark from branding/logo/prism-os-icon.svg
Item {
    id: mark

    property real size: 17
    property color color: UI.Style.inkAlpha(0.86, 0.86)

    implicitWidth: size
    implicitHeight: size

    Shape {
        width: 150
        height: 150
        preferredRendererType: Shape.CurveRenderer
        transform: [
            Translate { x: -18; y: 10.5 },
            Scale { xScale: mark.size / 150; yScale: mark.size / 150 }
        ]

        ShapePath {
            strokeWidth: -1
            fillColor: mark.color
            PathSvg { path: "M42 17 Q42 14 45 15 L71 28 V116 L42 132 Z M45 12 L74 -2 Q77 -4 80 -2 L138 26 Q141 28 138 30 L112 44 Z M74 65 L141 32 V62 L74 97 Z" }
        }
        ShapePath {
            strokeWidth: -1
            fillColor: "#d9ff00"
            PathSvg { path: "M93 103 H135 V116 H93 Z" }
        }
    }
}
