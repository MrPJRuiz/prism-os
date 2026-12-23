/* The installer's buttons are PrismOS.UI buttons in the large size (40px,
 * radius 10, 14px), the size of every Prism OS footer. This keeps the
 * installer pages' short form: primary for the accent button, quiet for a
 * text button.
 */
import QtQuick
import PrismOS.UI as UI

UI.Button {
    id: action
    Binding {
        target: action.background
        property: "color"
        when: action.primary
        value: action.down ? "#0747a8" : action.hovered ? "#085acb" : "#0864dc"
    }
    property bool primary: false
    property bool quiet: false

    kind: primary ? "primary" : (quiet ? "text" : "secondary")
    size: "large"
}
