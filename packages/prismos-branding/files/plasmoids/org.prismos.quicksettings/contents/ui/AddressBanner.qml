import QtQuick

// "This network isn't giving your PC an address", on the flyout's first page
// and among the Wi-Fi networks, with Try again.
Banner {
    id: note

    property var network: null
    readonly property bool needed: network !== null && network.address.missing

    warning: true
    title: needed ? network.address.title : ""
    text: needed ? network.address.text : ""
    actionText: needed ? network.address.actionText : ""
    actionEnabled: needed && !network.address.trying
    onAction: network.address.retry()
}
