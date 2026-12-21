pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.prismos.shell as PrismOS

// Arranged windows on the taskbar (ArrangeWindows.dc, board 1): left of
// Quick Settings, a small picture of the layout the desktop in use is
// arranged in, and a flyout to pick another or go back to arranging by
// hand. It takes no room on a desktop arranged by hand.
PlasmoidItem {
    id: arrange

    readonly property string layout: windows.layout
    // Settings > Personalisation > Taskbar can hide it. Undefined on a
    // taskbar older than that switch, which counts as shown.
    readonly property bool wanted: windows.running && windows.arranged && PrismOS.TaskbarStyle.arrangeIcon !== false
    readonly property var titles: ({
        "MasterStack": qsTr("Main and side"),
        "Columns": qsTr("Columns"),
        "CenterTile": qsTr("Centre focus"),
        "Stacked": qsTr("Stacked"),
        "Monocle": qsTr("One at a time"),
        "AutoGrid": qsTr("Grid"),
        "Emerge": qsTr("Scrolling strip"),
        "Off": qsTr("Arrange by hand")
    })

    PrismOS.ArrangedWindows {
        id: windows
        // The desktop on this taskbar's own screen.
        screenName: arrange.Window.window && arrange.Window.window.screen ? arrange.Window.window.screen.name : ""
    }

    function choose(kind: string): void {
        windows.setLayout(kind);
        expanded = false;
    }

    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: source => disconnectSource(source)
    }

    function openSettings(): void {
        PrismOS.AppLauncher.start(arrange.fullRepresentationItem ?? arrange, "org.prismos.settings", ["prismos-settings", "--page", "arrange"]);
        expanded = false;
    }

    onWantedChanged: {
        if (!wanted) {
            expanded = false;
        }
    }

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.icon: "view-grid"
    Plasmoid.title: qsTr("Arrange windows")
    Plasmoid.status: wanted ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.HiddenStatus
    toolTipMainText: titles[layout] || ""
    toolTipSubText: qsTr("Click to change")

    preferredRepresentation: compactRepresentation
    compactRepresentation: ArrangeButton {
        arrange: arrange
    }
    fullRepresentation: Flyout {
        arrange: arrange
    }

    Component.onCompleted: {
        if (Plasmoid.hasOwnProperty("activationTogglesExpanded")) {
            Plasmoid.activationTogglesExpanded = true;
        }
    }
}
