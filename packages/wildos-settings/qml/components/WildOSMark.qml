import QtQuick
import QtQuick.Shapes

// The Wild OS mark on its own, in the logo's blue to rose, at any size:
// About's top card. The path is the logo's, drawn in its 150 unit box.
Item {
    id: mark

    property real size: 44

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
            fillGradient: LinearGradient {
                x1: 0; y1: 17; x2: 0; y2: 113
                GradientStop { position: 0; color: "#edf8ff" }
                GradientStop { position: 0.5; color: "#78bfff" }
                GradientStop { position: 1; color: "#2075cf" }
            }
            PathSvg {
                path: "M25 18 L58 18 L85 73 L112 18 L139 18 L94 112 L71 112Z M145 24 L162 40 L145 56 L128 40Z"
            }
        }
    }
}
