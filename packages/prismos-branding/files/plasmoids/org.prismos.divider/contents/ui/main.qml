import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import PrismOS.UI as UI
import org.prismos.shell as PrismOS

// The 1px dividers in the design's taskbar: 28 px tall after Start in the
// apps pill, 24 px tall after the security chip in the status pill. The
// panel already puts 4 px between widgets, so sideMargin is what the design
// adds on top of that. On a rail at the left or right the line lies across
// the bar instead, 0.42 of its width long with a tenth of its width above
// and below, as the rail design has it.
PlasmoidItem {
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation
    // Only the apps divider (the 28 px one) can be turned off, in Settings >
    // Personalisation > Taskbar; the status pill keeps its line.
    Plasmoid.status: Plasmoid.configuration.lineHeight > 24 && PrismOS.TaskbarStyle.appsDivider === false
        ? PlasmaCore.Types.HiddenStatus : PlasmaCore.Types.ActiveStatus

    // The taskbar's size: the line and its margins scale with it.
    readonly property real s: PrismOS.TaskbarStyle.scale
    readonly property int sideMargin: Math.round(Plasmoid.configuration.sideMargin * s)
    readonly property bool vertical: PrismOS.TaskbarStyle.vertical
    readonly property int railMargin: Math.round(0.1 * PrismOS.TaskbarStyle.height)
    Layout.minimumWidth: vertical ? 0 : 1 + sideMargin * 2
    Layout.maximumWidth: vertical ? Number.POSITIVE_INFINITY : 1 + sideMargin * 2
    Layout.minimumHeight: vertical ? 1 + railMargin * 2 : 0
    Layout.maximumHeight: vertical ? 1 + railMargin * 2 : Number.POSITIVE_INFINITY

    fullRepresentation: Item {
        id: line
        readonly property real s: PrismOS.TaskbarStyle.scale

        Rectangle {
            anchors.centerIn: parent
            // The status divider sits between the Updates icon (5 px from its
            // slot's edge) and Quick settings (15 px of pill padding before
            // Wi-Fi), so centring it in its own slot left it 10 px from one
            // icon and 20 px from the other. 5 px to the right makes both 15.
            // Keyed off its 24 px height so taskbars already set up get it.
            // The rail stacks the icons without that pill padding, so there
            // it stays centred.
            anchors.horizontalCenterOffset: !PrismOS.TaskbarStyle.vertical && Plasmoid.configuration.lineHeight <= 24 ? Math.round(5 * line.s) : 0
            width: PrismOS.TaskbarStyle.vertical ? Math.round(0.42 * PrismOS.TaskbarStyle.height) : 1
            height: PrismOS.TaskbarStyle.vertical ? 1 : Math.round(Plasmoid.configuration.lineHeight * line.s)
            color: Plasmoid.configuration.lineHeight > 24 ? UI.Style.borderControl : UI.Style.borderGlass
        }
    }
}
