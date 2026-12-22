import QtCore
import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import QtQuick.Templates as T
import PrismOS.Files
import PrismOS.UI as UI

// Create shortcut and New > Shortcut: where the shortcut goes and what to call it, as in the
// Windows Create shortcut wizard, in one step.
UI.Dialog {
    id: dialog

    property url folder
    // The window the file chooser opens over.
    property var hostWindow: null
    property bool nameTouched: false
    // The clipboard's address, and the page's title when it came with one.
    property var copied: ({})
    readonly property var check: FileOps.checkShortcut(locationBox.text)
    property bool tried: false

    title: qsTr("Create a shortcut")
    text: qsTr("A shortcut opens a file, a folder, an app or a web page from here.")

    function show(target) {
        folder = target;
        copied = FileOps.clipboardLocation();
        nameTouched = false;
        tried = false;
        nameInput.text = "";
        locationInput.text = copied.text ?? "";
        suggestName();
        open();
        locationInput.forceActiveFocus();
        // Typing replaces it when it is not the one wanted.
        locationInput.selectAll();
    }

    function create() {
        tried = true;
        if (!check.ok) {
            locationInput.forceActiveFocus();
            return;
        }
        close();
        FileOps.newShortcut(folder, locationInput.text, nameInput.text);
    }

    function suggestName() {
        if (!nameTouched) {
            const title = locationInput.text === copied.text ? copied.name ?? "" : "";
            nameInput.text = check.ok ? title || check.name : "";
        }
    }

    function browsed(url) {
        const path = decodeURIComponent(url.toString()).replace(/^file:\/\//, "");
        locationInput.text = path;
        nameInput.forceActiveFocus();
        nameInput.selectAll();
    }

    onCheckChanged: suggestName()

    component Field: UI.TextField {
        property string label
        Layout.fillWidth: true
        Accessible.name: label
        Keys.onReturnPressed: dialog.create()
        Keys.onEnterPressed: dialog.create()
    }

    UI.Label {
        Layout.fillWidth: true
        text: qsTr("Location")
        font.weight: UI.Style.weightMedium
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Field {
            id: locationBox
            label: qsTr("Location")
            placeholderText: qsTr("~/Documents/Budget 2026.ods or www.example.com")
            error: dialog.tried && !dialog.check.ok
        }

        UI.Button {
            id: browseButton
            text: qsTr("Browse…")
            onClicked: browseMenu.popup(browseButton, 0, browseButton.height + 4)
        }
    }

    UI.Menu {
        id: browseMenu
        popupType: T.Popup.Window
        entries: [
            { text: qsTr("File"), icon: "document", run: () => fileDialog.open() },
            { text: qsTr("Folder"), icon: "folder", run: () => folderDialog.open() }
        ]
    }

    FileDialog {
        id: fileDialog
        title: qsTr("Choose a file")
        parentWindow: dialog.hostWindow
        currentFolder: StandardPaths.writableLocation(StandardPaths.HomeLocation)
        onAccepted: dialog.browsed(selectedFile)
    }

    FolderDialog {
        id: folderDialog
        title: qsTr("Choose a folder")
        parentWindow: dialog.hostWindow
        currentFolder: StandardPaths.writableLocation(StandardPaths.HomeLocation)
        onAccepted: dialog.browsed(selectedFolder)
    }

    UI.Label {
        Layout.fillWidth: true
        visible: dialog.tried && !dialog.check.ok
        text: dialog.check.error ?? ""
        font.pixelSize: UI.Style.px(12)
        color: UI.Style.danger
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }

    UI.Label {
        Layout.fillWidth: true
        Layout.topMargin: 6
        text: qsTr("Name")
        font.weight: UI.Style.weightMedium
    }

    Field {
        id: nameBox
        label: qsTr("Name")
        placeholderText: qsTr("What to call the shortcut")
    }

    property alias locationInput: locationBox
    property alias nameInput: nameBox

    Connections {
        target: nameBox
        function onTextEdited() {
            dialog.nameTouched = nameBox.text.length > 0;
        }
    }

    buttons: [
        UI.Button {
            text: qsTr("Cancel")
            onClicked: dialog.close()
        },
        UI.Button {
            kind: "primary"
            text: qsTr("Create")
            enabled: dialog.locationInput.text.trim().length > 0
            onClicked: dialog.create()
        }
    ]
}
