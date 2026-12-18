import QtQuick
import QtQuick.Shapes
import WildOS.UI as UI

// The Wild OS mark, filled, as the Wild OS section's sidebar item and its
// summary bar draw it.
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
            strokeColor: "transparent"
            fillColor: mark.color
            PathSvg {
                path: "M25 18 L58 18 L85 73 L112 18 L139 18 L94 112 L71 112Z"
            }
        }

        ShapePath {
            strokeColor: "transparent"
            fillColor: mark.color
            PathSvg {
                path: "M145 24 L162 40 L145 56 L128 40Z"
            }
        }
    }
}
