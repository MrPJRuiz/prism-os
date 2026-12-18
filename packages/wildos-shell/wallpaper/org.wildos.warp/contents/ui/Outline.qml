import QtQuick
import QtQuick.Shapes

// The logo's W and diamond as a white stroke, never filled, on a layer of
// its own for OpacityMask to cut the spectrum with. Sizes are in the logo's
// units; `pad` is the room left around the path's bounds.
Item {
    id: outline

    property real unit: 1
    property real pad: 0
    property real lineWidth: 1

    visible: false
    layer.enabled: true
    // Shape's default renderer leaves edges aliased; this one keeps its
    // mitred corners exact, so the layer smooths them instead.
    layer.samples: 4

    Shape {
        x: (outline.pad - 23.66) * outline.unit
        y: (outline.pad - 17) * outline.unit

        ShapePath {
            scale: Qt.size(outline.unit, outline.unit)
            fillColor: "transparent"
            strokeColor: "white"
            strokeWidth: outline.lineWidth * outline.unit
            joinStyle: ShapePath.MiterJoin
            // SVG's default. The W's tips meet at about 60 degrees, which
            // needs a limit of 2; at Qt's default of 2 they could bevel.
            miterLimit: 4

            PathSvg {
                path: "M25 18 L58 18 L85 73 L112 18 L139 18 L94 112 L71 112Z M145 24 L162 40 L145 56 L128 40Z"
            }
        }
    }
}
