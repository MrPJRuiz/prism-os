// Run alongside the clock widget using test-prism-notifications.sh.
import QtQuick
import QtTest
import org.kde.notificationmanager as NM
import "NotificationTargets.js" as Targets

Item {
    width: 420
    height: 360
    NotificationItem {
        id: card
        width: 380
        toast: true
        notification: ({})
    }
    SignalSpy { id: opened; target: card; signalName: "defaultActionInvoked" }
    SignalSpy { id: chosen; target: card; signalName: "actionInvoked" }
    SignalSpy { id: dismissed; target: card; signalName: "closeRequested" }
    Dispatch { id: dispatch }

    TestCase {
        name: "PrismNotifications"
        when: windowShown
        function init() {
            dispatch.destination = ""
            dispatch.expanded = true
            card.toast = true
            card.notification = ({})
            opened.clear()
            chosen.clear()
            dismissed.clear()
        }
        function button(text) {
            return card.stops().find(b => b.visible && b.text === text)
        }
        function model(service, entry, hasDefault) {
            return {
                closed: false, action: "", behavior: -1,
                data: function(index, role) {
                    if (role === NM.Notifications.HasDefaultActionRole) return hasDefault
                    if (role === NM.Notifications.NotifyRcNameRole) return service
                    if (role === NM.Notifications.DesktopEntryRole) return entry
                },
                close: function(index) { this.closed = true },
                invokeAction: function(index, name, behavior) {
                    this.action = name
                    this.behavior = behavior
                },
                invokeDefaultAction: function(index, behavior) {
                    this.invokeAction(index, "default", behavior)
                }
            }
        }
        function test_priority() {
            const portal = model("networkmanagement", "org.kde.kded6", true)
            dispatch.invokeDefault(portal, 0, false)
            compare(portal.action, "default")
            compare(portal.behavior, NM.Notifications.Close)
            compare(dispatch.destination, "")
            dispatch.invokeAction(portal, 0, "login", true)
            compare(portal.action, "login")
            compare(portal.behavior, NM.Notifications.None)
        }
        function test_resident() {
            const resident = model("", "org.prismos.backup.desktop", false)
            dispatch.invokeDefault(resident, 0, true)
            compare(dispatch.destination, "org.prismos.backup")
            verify(!resident.closed)
        }
        function test_missingTargetIsNotClosed() {
            const missing = model("", "missing-app", false)
            dispatch.invokeDefault(missing, 0, false)
            verify(!missing.closed)
            verify(dispatch.expanded)
        }
        function test_services_data() {
            return Object.entries({
                networkmanagement: "network", bluedevil: "bluetooth", powerdevil: "power",
                freespacenotifier: "storage", "org.kde.kded.smart": "hardwarecenter",
                devicenotifications: "devices", printmanager: "printers",
                kded_bolt: "thunderbolt", kaccess: "accessibility", phonon: "sound"
            }).map(([tag, page]) => ({tag, page}))
        }
        function test_services(row) {
            card.notification = {notifyRcName: row.tag, desktopEntry: "org.kde.kded6"}
            const source = model(row.tag, card.notification.desktopEntry, false)
            dispatch.invokeDefault(source, 0, false)
            compare(dispatch.destination, row.page)
            verify(source.closed)
            button("Open").activate()
            compare(opened.count, 1)
            card.toast = false
            card.activate()
            compare(opened.count, 2)
        }
        function test_apps() {
            for (const app of ["backup", "report", "screenshot", "settings", "taskmanager"]) {
                const id = "org.prismos." + app
                compare(Targets.fallback("", id + ".desktop").entry, id)
                verify(Targets.fallback("", id).path.endsWith("/" + id + ".desktop"))
            }
            for (const id of ["oom-notifier", "oom_notifier"])
                compare(Targets.fallback(id, "").entry, "org.prismos.taskmanager")
        }
        function test_noTarget() {
            for (const id of ["", "org.kde.kded6", "org.kde.plasmashell", "missing-app", "../org.prismos.settings"]) {
                card.notification = {desktopEntry: id}
                verify(!button("Open"))
                card.activate()
                button("Dismiss").activate()
            }
            compare(opened.count, 0)
            compare(dismissed.count, 5)
        }
        function test_explicitActions() {
            card.notification = {hasDefaultAction: true, actionNames: ["later", "install"],
                                 actionLabels: ["Later", "Install now"]}
            wait(0)
            button("Install now").activate()
            compare(chosen.signalArguments[0][0], "install")
            compare(opened.count, 0)
            card.activate()
            compare(opened.count, 1)
        }
        function test_mouseAfterHidden() {
            card.notification = {closable: false}
            verify(!button("Dismiss"))
            card.notification = {hasDefaultAction: true, summary: "Message"}
            waitForRendering(card)
            mouseClick(button("Open"))
            compare(opened.count, 1)
            mouseClick(button("Dismiss"))
            compare(dismissed.count, 1)
            compare(opened.count, 1)
        }
        function test_activeJob() {
            card.notification = {type: NM.Notifications.JobType, killable: true,
                                 desktopEntry: "org.prismos.files", percentage: 25}
            verify(!card.clickable)
            card.activate()
            compare(opened.count, 0)
            card.close()
            verify(card.notification.dismissed)
            compare(dismissed.count, 0)
        }
        function test_critical() {
            card.notification = {urgency: NM.Notifications.CriticalUrgency,
                                 actionNames: ["review"], actionLabels: ["Review"]}
            wait(0)
            button("Review").activate()
            compare(chosen.signalArguments[0][0], "review")
            verify(!button("Open"))
        }
    }
}
