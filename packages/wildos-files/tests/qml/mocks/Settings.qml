pragma Singleton

import QtQuick

QtObject {
    property bool compactView: false
    property bool itemCheckBoxes: false
    property bool singleClick: false
    property string underlineTitles: "hover"
    property var columnWidths: ({})
}
