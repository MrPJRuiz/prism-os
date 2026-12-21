import QtQuick
import QtQuick.Layouts
import PrismOS.Settings
import PrismOS.UI as UI

// Update history (Updates > Update history), after Windows Update's own:
// every update this PC installed, newest first, in three groups. Prism OS
// builds; apps, Flatpak ones the Store or the overnight update brought and
// apps from a Debian source; and the rest of the system. Read from
// PackageKit and from the record System > History keeps, so updates the
// Store, the automatic updates and a terminal installed are all here. A row
// opens to the packages and versions it brought.
PageScroll {
    id: page

    property date now: new Date()

    // The record catches up with anything installed since it last looked.
    Component.onCompleted: History.refresh()

    readonly property var updates: Updates.history.filter(e => e.kind === "update")

    function isPrismOS(name) {
        return name.startsWith("prismos");
    }

    function versionOf(entry, name) {
        return entry.versions && entry.versions[name] ? entry.versions[name] : "";
    }

    function whenText(entry) {
        page.now;
        const day = Format.dayText(entry.when);
        if (!entry.succeeded) {
            return day.length > 0 ? qsTr("Did not finish, %1").arg(day) : qsTr("Did not finish");
        }
        if (entry.auto) {
            return day.length > 0 ? qsTr("Installed automatically %1").arg(day) : qsTr("Installed automatically");
        }
        return day.length > 0 ? qsTr("Installed %1").arg(day) : qsTr("Installed");
    }

    function packageLines(entry, names) {
        return names.map(n => {
            const v = versionOf(entry, n);
            return v.length > 0 ? qsTr("%1 %2").arg(n).arg(v) : n;
        }).join("\n");
    }

    readonly property var prismos: updates.filter(e => e.packages.some(isPrismOS)).map(e => ({
        title: !e.succeeded ? qsTr("Prism OS update that did not finish")
            : e.build > 0 ? qsTr("Prism OS build %1").arg(e.build) : qsTr("Prism OS update"),
        description: whenText(e),
        details: packageLines(e, e.packages.filter(isPrismOS))
    }))

    readonly property var apps: {
        const out = [];
        for (const e of Updates.history) {
            if (e.kind === "apps") {
                for (const a of e.apps) {
                    out.push({ name: a.name && a.name.length > 0 ? a.name : a.id, version: a.version || "", entry: e, details: a.id });
                }
            } else if (e.kind === "update" && e.succeeded) {
                for (const name of e.packages) {
                    const d = Updates.describe(name);
                    if (d.group === "app" || d.group === "browser") {
                        out.push({ name: d.title.length > 0 ? d.title : name, version: versionOf(e, name), entry: e, details: packageLines(e, [name]) });
                    }
                }
            }
        }
        return out.map(x => ({
            title: x.name,
            description: x.version.length > 0 ? qsTr("Version %1. %2").arg(x.version).arg(whenText(x.entry)) : whenText(x.entry),
            details: x.details
        }));
    }

    readonly property var others: updates.map(e => ({
        entry: e,
        names: e.packages.filter(n => {
            if (isPrismOS(n)) {
                return false;
            }
            const g = Updates.describe(n).group;
            return !e.succeeded || (g !== "app" && g !== "browser");
        })
    })).filter(x => x.names.length > 0).map(x => ({
        title: !x.entry.succeeded ? qsTr("Updates that did not finish")
            : x.names.length === 1 ? qsTr("1 system update") : qsTr("%1 system updates").arg(x.names.length),
        description: whenText(x.entry),
        details: packageLines(x.entry, x.names)
    }))

    UI.Label {
        Layout.fillWidth: true
        text: qsTr("Updates this PC has installed, newest first. Select one to see what it changed and the versions it brought.")
        color: UI.Style.inkMuted
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
    }

    UI.Card {
        Layout.fillWidth: true
        visible: Updates.history.length === 0

        UI.SettingRow {
            width: parent.width
            iconName: "info"
            title: qsTr("Nothing installed yet")
            description: qsTr("Updates appear here once they are installed.")
        }
    }

    Repeater {
        model: [
            { title: qsTr("Prism OS updates"), rows: page.prismos },
            { title: qsTr("App updates"), rows: page.apps },
            { title: qsTr("Other updates"), rows: page.others }
        ]

        ColumnLayout {
            id: section
            required property var modelData
            Layout.fillWidth: true
            visible: modelData.rows.length > 0
            spacing: 10

            SectionTitle {
                text: section.modelData.title
            }

            UI.Card {
                Layout.fillWidth: true

                Column {
                    width: parent.width

                    Repeater {
                        model: section.modelData.rows

                        UI.SettingRow {
                            id: row
                            required property var modelData
                            property bool open: false
                            width: parent.width
                            title: modelData.title
                            description: modelData.description
                            interactive: modelData.details.length > 0
                            Accessible.role: Accessible.Button
                            onClicked: open = !open

                            UI.Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: row.interactive
                                name: row.open ? "chevron-up" : "chevron-down"
                                size: 16
                                color: UI.Style.inkMuted
                            }

                            below: UI.Label {
                                width: parent ? parent.width : 0
                                visible: row.open
                                text: row.modelData.details
                                size: 12.5
                                color: UI.Style.inkMuted
                                wrapMode: Text.Wrap
                                elide: Text.ElideNone
                                textFormat: Text.PlainText
                            }
                        }
                    }
                }
            }
        }
    }
}
