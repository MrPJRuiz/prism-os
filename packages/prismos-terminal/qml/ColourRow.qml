import QtQuick
import PrismOS.UI as UI

// One of the scheme's colours: the disc shows it and opens the colour
// picker, and a colour of your own can be given back to the scheme.
UI.SettingRow {
    id: row

    // A colour of your own as #rrggbb, empty while the scheme's is used.
    property string own
    property color colour
    signal chosen(string colour)

    UI.LinkButton {
        anchors.verticalCenter: parent.verticalCenter
        visible: row.own.length > 0
        text: qsTr("Use the scheme's colour")
        Accessible.description: row.title
        onClicked: row.chosen("")
    }

    UI.Swatch {
        anchors.verticalCenter: parent.verticalCenter
        size: 26
        colour: row.colour
        name: row.title
        selected: row.own.length > 0
        Accessible.role: Accessible.Button
        onClicked: picker.show(row.colour)
    }

    UI.ColourPickerDialog {
        id: picker
        title: row.title
        onPicked: colour => row.chosen(colour.toString())
    }
}
