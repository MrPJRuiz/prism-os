import QtQuick
import QtQuick.Templates as T
import PrismOS.Settings
import PrismOS.UI as UI

// The six Prism OS accents as Personalisation.dc.html draws them: 32px
// discs 12px apart, the chosen one ringed in its own colour with a gap of
// window between. Home, Personalisation and Colours all use this one picker.
// Picking writes kdeglobals through System.setAccent, so every app follows.
// The seventh disc is any colour: a rainbow that opens the colour picker,
// filled with that colour once one of your own is in use. Windows mode's
// border picks from the same discs, with its own colour and apply.
Row {
    id: picker

    property int size: 32
    property color colour: System.accent
    property var apply: colour => System.setAccent(colour)
    property string name: qsTr("Accent colour")
    property alias chooserTitle: chooser.title
    readonly property bool ownColour: !UI.Style.accents.some(a => Qt.colorEqual(a.colour, picker.colour))

    spacing: 12
    Accessible.role: Accessible.Grouping
    Accessible.name: name

    Repeater {
        model: UI.Style.accents

        T.AbstractButton {
            id: swatch

            required property var modelData
            readonly property bool selected: Qt.colorEqual(picker.colour, modelData.colour)

            width: picker.size
            height: picker.size
            padding: 0
            hoverEnabled: true
            focusPolicy: Qt.StrongFocus
            Accessible.role: Accessible.RadioButton
            Accessible.name: modelData.name
            Accessible.checked: selected
            onClicked: picker.apply(modelData.colour)

            background: Rectangle {
                radius: width / 2
                color: swatch.down ? Qt.darker(swatch.modelData.colour, 1.08)
                     : swatch.hovered ? Qt.lighter(swatch.modelData.colour, 1.08)
                     : swatch.modelData.colour
                Behavior on color {
                    ColorAnimation { duration: UI.Style.hoverDuration }
                }

                Rectangle {
                    visible: swatch.selected
                    anchors.fill: parent
                    anchors.margins: -5
                    radius: width / 2
                    color: "transparent"
                    border.width: 2
                    border.color: swatch.modelData.colour
                }

                UI.FocusRing {
                    visible: swatch.visualFocus
                    anchors.margins: swatch.selected ? -8 : -4
                    targetRadius: width / 2
                }
            }

            UI.Tooltip {
                text: swatch.modelData.name
                visible: swatch.hovered
            }
        }
    }

    CustomColourSwatch {
        size: picker.size
        colour: picker.colour
        chosen: picker.ownColour
        onClicked: chooser.show(picker.colour)
    }

    UI.ColourPickerDialog {
        id: chooser
        title: qsTr("Your own accent colour")
        onPicked: colour => picker.apply(colour)
    }
}
