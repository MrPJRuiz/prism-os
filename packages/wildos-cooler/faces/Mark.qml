import QtQuick
import QtQuick.Shapes

// The Wild OS mark as the board draws it: two shapes in a 150 unit box.
Item {
    id: mark

    property real size: 38
    property color colour: "#ffffff"

    width: size
    height: size
    opacity: 0.95

    Shape {
        x: -18 * mark.size / 150
        y: 10.5 * mark.size / 150
        scale: mark.size / 150
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: "transparent"
            fillColor: mark.colour
            PathSvg { path: "M25 18 L58 18 L85 73 L112 18 L139 18 L94 112 L71 112Z" }
        }

        ShapePath {
            strokeColor: "transparent"
            fillColor: mark.colour
            PathSvg { path: "M145 24 L162 40 L145 56 L128 40Z" }
        }
    }
}
