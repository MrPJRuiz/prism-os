import QtQuick
import QtQuick.Shapes

// The Wild OS mark on its tile, 64px, as the recovery boards draw it.
Item {
    implicitWidth: 64
    implicitHeight: 64

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1.3
        radius: 15
        color: "#0c203c"
    }

    Shape {
        // The mark's own box is 150 wide from x 18, y -10.5; it fills the
        // middle 74% of the tile.
        x: 64 * 0.13
        y: 64 * 0.13
        width: 64 * 0.74
        height: 64 * 0.74
        preferredRendererType: Shape.CurveRenderer
        transform: [
            Translate { x: -18; y: 10.5 },
            Scale { xScale: 64 * 0.74 / 150; yScale: 64 * 0.74 / 150 }
        ]

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: 0; y1: 17; x2: 0; y2: 113
                GradientStop { position: 0; color: "#edf8ff" }
                GradientStop { position: 0.5; color: "#78bfff" }
                GradientStop { position: 1; color: "#2075cf" }
            }
            PathSvg { path: "M25 18 L58 18 L85 73 L112 18 L139 18 L94 112 L71 112Z M145 24 L162 40 L145 56 L128 40Z" }
        }
    }
}
