import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import PrismOS.Settings
import PrismOS.UI as UI

// Display > Graphics driver, shown on PCs with an NVIDIA card: the open
// driver Prism OS ships, or NVIDIA's driver as NVIDIA builds it in a series
// of the person's choosing that drives the card (Graphics,
// settings-graphics-driver). Debian's build (550) only where no such series
// exists, where it is installed already, or where NVIDIA's own build could
// not be installed on this PC (#368). Everything happens here; with Secure Boot on,
// the one step outside Prism OS is typing a code into the firmware's own blue
// screen at the next restart, so the page shows that code and what to press.
PageScroll {
    id: page

    // What the cards show as chosen: what is installed, until a card is picked.
    // "open", "nvidia" (Debian's build) or "nvidia-own" (NVIDIA's).
    readonly property string installed: Graphics.nvidiaBuild === "nvidia" ? "nvidia-own"
        : Graphics.nvidiaBuild === "debian" ? "nvidia" : "open"
    // A card NVIDIA's build drives starts on it, with no NVIDIA driver yet or
    // with Debian's 550 installed: that has no explicit sync, so Xwayland
    // games flicker on it. Picked only; nothing changes until the button.
    // Not after the trial put the open driver back, nor after NVIDIA's build
    // failed to install here, when Debian's is offered in its place.
    property string choice: (page.installed === "nvidia" || (page.installed === "open" && !Graphics.trialFailed))
        && Graphics.canUseNvidiaBuild && !page.debianFallback ? "nvidia-own" : page.installed
    readonly property bool debianFallback: Graphics.nvidiaBuildRefused && Graphics.canUseDebianBuild && page.installed !== "nvidia-own"
    readonly property bool offerDebian: page.installed === "nvidia" || page.debianFallback
        || (!Graphics.canUseNvidiaBuild && Graphics.canUseDebianBuild)
    readonly property string installedChannel: Graphics.driverChannels.beta
        && Graphics.nvidiaSeries === Graphics.driverChannels.beta.split(".")[0] ? "beta" : "latest"
    property string channel: page.installedChannel
    readonly property string targetVersion: Graphics.driverChannels[page.channel] || ""
    readonly property bool sameChannel: page.installed === "nvidia-own" && page.channel === page.installedChannel
    readonly property bool updateAvailable: page.sameChannel && Graphics.newerDriver(page.targetVersion, Graphics.nvidiaVersion)
    readonly property bool checking: Updates.state === "checking" || Graphics.refreshingChannels
    readonly property bool updateBusy: page.checking || Updates.state === "installing"
    property bool requestedCheck: false
    property string checkMessage: ""
    onChannelChanged: page.checkMessage = ""
    readonly property bool changing: page.choice !== page.installed
        || (page.choice === "nvidia-own" && page.targetVersion.length > 0 && (!page.sameChannel || page.updateAvailable))

    // 550 lacks the explicit sync Xwayland needs (555 and newer), so
    // Minecraft Java and other X11 games flicker, tear or crash in full
    // screen. Where it is installed and NVIDIA's build drives the card, the
    // page recommends switching; it never switches by itself.
    component DebianCard: UI.ChoiceCard {
        Layout.fillWidth: true
        title: qsTr("NVIDIA's driver, built by Debian")
        description: page.debianFallback
            ? qsTr("NVIDIA's own build could not be installed on this PC, so this one is here instead. Faster in games and 3D than the open driver. Version 550 as Debian ships it, which is buggier, particularly with VSync: with VSync off games can flicker and tear, and games that run through Xwayland, like Minecraft Java Edition, can crash in full screen. Turning on VSync in a game's settings avoids most of it.")
            : Graphics.canUseNvidiaBuild
            ? qsTr("Installed now. Version 550 as Debian ships it, which Prism OS no longer offers for this card: it is buggier, particularly with VSync. With VSync off games can flicker and tear, and games that run through Xwayland, like Minecraft Java Edition, can crash in full screen. NVIDIA's own build above fixes that.")
            : qsTr("Faster in games and 3D than the open driver. Version 550 as Debian ships it, the one NVIDIA driver on offer for this card. It is buggier than NVIDIA's own build, particularly with VSync: with VSync off games can flicker and tear, and games that run through Xwayland, like Minecraft Java Edition, can crash in full screen. Turning on VSync in a game's settings avoids most of it.")
        showIndicator: true
        checkable: false
        checked: page.choice === "nvidia"
        enabled: !Graphics.busy
        onClicked: page.choice = "nvidia"
    }

    Notice {
        id: notice
        Layout.fillWidth: true
    }

    Connections {
        target: Updates
        function onStateChanged() {
            if (Updates.state === "checking" || Updates.state === "installing")
                return;
            if (Updates.state === "error" || Updates.checkFailed || Updates.skippedSources.length > 0) {
                if (page.requestedCheck)
                    page.checkMessage = qsTr("The check was incomplete. See Updates for details.");
                page.requestedCheck = false;
                return;
            }
            if (!Graphics.busy && Graphics.canUseNvidiaBuild)
                Graphics.refreshChannels();
        }
    }

    Connections {
        target: Graphics
        function onChannelsChecked(success) {
            if (!page.requestedCheck)
                return;
            page.requestedCheck = false;
            page.checkMessage = !success ? qsTr("Could not read the available NVIDIA releases.")
                : page.updateAvailable ? qsTr("NVIDIA %1 is available.").arg(page.targetVersion)
                : Updates.updates.some(item => item.name === "prismos-settings")
                    ? qsTr("Install the Settings update, then reopen this page to check the latest driver list.")
                : !page.sameChannel ? qsTr("Available for this card: NVIDIA %1.").arg(page.targetVersion)
                : qsTr("No newer driver is available through Prism OS for this release.");
        }
        function onChanged() {
            if (!Graphics.busy && Graphics.error.length > 0) {
                notice.show(qsTr("The driver was not changed"), page.debianFallback && page.installed === "open"
                    ? qsTr("%1 Debian's build of NVIDIA's driver is below to try instead.").arg(Graphics.error) : Graphics.error, true);
                page.choice = page.installed;
                page.channel = page.installedChannel;
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        visible: !Graphics.busy && Graphics.enrolCode.length > 0
        onVisibleChanged: if (visible) page.contentY = 0
        implicitHeight: instructions.implicitHeight + 40
        color: "#101010"
        border.color: "#ffdc36"
        border.width: 4
        radius: 12
        ColumnLayout {
            id: instructions
            anchors.fill: parent
            anchors.margins: 20
            spacing: 10
            UI.Label {
                Layout.fillWidth: true
                text: qsTr("Secure Boot · Save this code before restarting")
                size: 21
                color: "#ffdc36"
                font.weight: UI.Style.weightSemiBold
                wrapMode: Text.WordWrap
            }
            UI.Label {
                text: Graphics.enrolCode
                size: 34
                color: "white"
                font.letterSpacing: 3
            }
            UI.Label {
                Layout.fillWidth: true
                text: qsTr("1. On the blue screen, press any key immediately. Prism OS requests 30 seconds, but the countdown may be shorter.\n2. Choose Enroll MOK → Continue → Yes to trust the driver key.\n3. Type the code above and press Enter. Nothing appears as you type.\n4. Choose Reboot. If you miss the screen, restart again with the same code.")
                size: 16
                color: "white"
                wrapMode: Text.WordWrap
            }
        }
    }

    // The first start-up with NVIDIA's driver never showed a desktop, and
    // graphics-driver-trial went back to the open driver.
    UI.Card {
        Layout.fillWidth: true
        visible: Graphics.trialFailed && !Graphics.nvidiaInstalled && !Graphics.busy
        tinted: true
        padding: 18

        ColumnLayout {
            width: parent.width
            spacing: 8

            UI.Label {
                Layout.fillWidth: true
                text: qsTr("NVIDIA's driver did not start on this PC")
                font.weight: UI.Style.weightSemiBold
                wrapMode: Text.WordWrap
            }

            UI.Label {
                Layout.fillWidth: true
                text: qsTr("The desktop never appeared with it, so Prism OS put the open driver back. What the PC was doing at the time is saved in /var/log/prismos/graphics-driver.")
                color: UI.Style.inkMuted
                wrapMode: Text.WordWrap
            }
        }
    }

    UI.Card {
        Layout.fillWidth: true
        visible: Graphics.hasAmd || !Graphics.hasNvidia
        UI.SettingRow {
            width: parent.width
            iconName: "chip"
            title: Graphics.hasAmd ? qsTr("AMD graphics") : qsTr("System graphics driver")
            description: Graphics.hasAmd
                ? qsTr("Prism OS includes AMDGPU and Mesa with RADV Vulkan support for compatible cards. Drivers update with the system.")
                : qsTr("Prism OS updates built-in graphics drivers with the system. No NVIDIA card was detected.")
        }
    }

    UI.Card {
        Layout.fillWidth: true
        visible: Graphics.hasNvidia

        Column {
            width: parent.width

            UI.SettingRow {
                iconName: "chip"
                title: Graphics.nvidiaName
                description: Graphics.restartNeeded && Graphics.nvidiaVersion.length > 0
                    ? qsTr("NVIDIA %1 is installed. Restart to start using it.").arg(Graphics.nvidiaVersion)
                    : Graphics.driverInUse === "nvidia" && Graphics.nvidiaVersion.length > 0
                    ? (Graphics.nvidiaBuild === "nvidia" ? qsTr("Using NVIDIA's driver %1, built by NVIDIA").arg(Graphics.nvidiaVersion)
                       : qsTr("Using NVIDIA's driver %1, built by Debian").arg(Graphics.nvidiaVersion))
                    : Graphics.driverInUse === "nvidia" ? qsTr("Using NVIDIA's driver")
                    : Graphics.driverInUse === "nouveau" ? qsTr("Using the open driver")
                    : qsTr("No driver is using it yet")
            }
        }
    }

    ColumnLayout {
        visible: Graphics.hasNvidia
        Layout.fillWidth: true
        spacing: 10

        SectionTitle {
            text: qsTr("Driver")
        }

        UI.ChoiceCard {
            Layout.fillWidth: true
            title: qsTr("Open driver (built in)")
            description: qsTr("Comes with Prism OS and works on every NVIDIA card. Fine for everyday use, slower in games and 3D.")
            showIndicator: true
            checkable: false
            checked: page.choice === "open"
            enabled: !Graphics.busy
            onClicked: page.choice = "open"
        }

        UI.ChoiceCard {
            Layout.fillWidth: true
            visible: Graphics.canUseNvidiaBuild || page.offerDebian
            title: qsTr("NVIDIA's driver, built by NVIDIA")
            note: Graphics.canUseNvidiaBuild ? qsTr("Recommended") : ""
            description: Graphics.canUseNvidiaBuild
                ? qsTr("Choose a release for this graphics card below. Latest is recommended for games.")
                : qsTr("None of the versions Prism OS offers support this card, so it can't use it.")
            showIndicator: true
            checkable: false
            checked: page.choice === "nvidia-own"
            enabled: !Graphics.busy && Graphics.canUseNvidiaBuild
            onClicked: page.choice = "nvidia-own"
        }

        UI.Card {
            Layout.fillWidth: true
            visible: page.choice === "nvidia-own" && Graphics.canUseNvidiaBuild

            Column {
                width: parent.width

                UI.SettingRow {
                    id: versionRow
                    iconName: "chip"
                    title: qsTr("Driver release")
                    description: page.channel === "beta"
                        ? qsTr("NVIDIA %1 is a Vulkan developer beta. Some games may crash or run slower. Choose Latest to switch back.").arg(page.targetVersion)
                        : page.targetVersion.includes(".")
                            ? qsTr("Prism OS currently lists NVIDIA %1 for this card. Check for updates to refresh the list.").arg(page.targetVersion)
                            : qsTr("Installs the newest compatible stable driver in the %1 series.").arg(page.targetVersion)

                    UI.ComboBox {
                        anchors.verticalCenter: parent.verticalCenter
                        Accessible.name: versionRow.title
                        enabled: !Graphics.busy && !page.updateBusy
                        model: Graphics.driverChannels.beta
                            ? [{value: "latest", text: qsTr("Latest")}, {value: "beta", text: qsTr("Beta")}]
                            : [{value: "latest", text: qsTr("Latest")}]
                        currentIndex: page.channel === "beta" ? 1 : 0
                        onActivated: index => page.channel = model[index].value
                    }
                }

                UI.SettingRow {
                    visible: !Graphics.busy
                    title: qsTr("Driver updates")
                    description: page.checking ? qsTr("Checking for updates…")
                        : page.checkMessage || (page.updateAvailable
                            ? qsTr("NVIDIA %1 is available.").arg(page.targetVersion)
                            : page.channel === "beta" ? qsTr("New beta versions come with Prism OS updates.")
                            : qsTr("Check Prism OS and NVIDIA’s package repository for a newer stable driver."))
                    UI.Button {
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("Check for updates")
                        enabled: Updates.available && !page.updateBusy
                        onClicked: {
                            page.checkMessage = "";
                            page.requestedCheck = true;
                            Updates.check();
                            if (page.requestedCheck && !page.checking) {
                                page.requestedCheck = false;
                                page.checkMessage = qsTr("Check whether updates are paused in Settings.");
                            }
                        }
                    }
                }
            }
        }

        UI.SettingRow {
            Layout.fillWidth: true
            visible: Graphics.refreshingChannels && !Graphics.canUseNvidiaBuild
            title: qsTr("Checking compatible driver releases…")
        }

        DebianCard {
            visible: page.offerDebian
        }

        // Kepler (GTX 600 and 700) and older: no driver of NVIDIA's on offer
        // supports them on this kernel.
        UI.Card {
            Layout.fillWidth: true
            visible: !Graphics.refreshingChannels && !Graphics.canUseNvidiaBuild && !page.offerDebian
            tinted: true
            padding: 18

            ColumnLayout {
                width: parent.width

                UI.Label {
                    Layout.fillWidth: true
                    text: qsTr("NVIDIA's current drivers no longer support this card, so the open driver is the one for it. It runs the desktop, video and lighter games.")
                    color: UI.Style.inkMuted
                    wrapMode: Text.WordWrap
                }
            }
        }

        UI.Button {
            visible: page.changing && !Graphics.busy && !Graphics.refreshingChannels
            enabled: !page.updateBusy
            text: page.choice === "open" ? qsTr("Go back to the open driver")
                : page.choice === "nvidia-own" && page.updateAvailable ? qsTr("Update to NVIDIA %1").arg(page.targetVersion)
                : page.choice === "nvidia-own" && page.channel === "beta" ? qsTr("Install NVIDIA Beta %1").arg(page.targetVersion)
                : page.choice === "nvidia-own" ? qsTr("Install NVIDIA %1").arg(page.targetVersion)
                : qsTr("Install Debian's NVIDIA driver")
            onClicked: Graphics.useDriver(page.choice, page.choice === "nvidia-own" ? page.channel : "")
        }
    }

    // While the helper works: the stages it goes through, the same ones the
    // install card shows with Settings closed. Five for an install, two for
    // going back to the open driver.
    UI.Card {
        id: progressCard
        Layout.fillWidth: true
        visible: Graphics.busy
        padding: 18

        property bool details: false

        ColumnLayout {
            width: parent.width
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                UI.Label {
                    Layout.fillWidth: true
                    text: Graphics.plan === "remove" ? qsTr("Going back to the open driver")
                        : Graphics.installingVersion.length > 0 ? qsTr("Installing NVIDIA's driver, version %1").arg(Graphics.installingVersion)
                        : qsTr("Installing NVIDIA's driver")
                    size: 14.5
                    font.weight: UI.Style.weightSemiBold
                    wrapMode: Text.WordWrap
                }

                UI.Label {
                    // Before the first stage starts the helper is waiting
                    // for the password.
                    text: Graphics.stageNumber > 0 ? qsTr("Step %1 of %2").arg(Graphics.stageNumber).arg(Graphics.stages.length) : Graphics.step
                    size: 12.5
                    color: UI.Style.inkMuted
                }
            }

            UI.ProgressBar {
                Layout.fillWidth: true
                from: 0
                to: 1
                value: Graphics.progress
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 9

                Repeater {
                    model: Graphics.stages

                    RowLayout {
                        id: stageRow
                        required property var modelData
                        readonly property string state_: modelData.state

                        Layout.fillWidth: true
                        spacing: 10

                        Item {
                            Layout.alignment: Qt.AlignTop
                            implicitWidth: 16
                            implicitHeight: 16

                            UI.Icon {
                                anchors.centerIn: parent
                                visible: stageRow.state_ === "done" || stageRow.state_ === "failed"
                                name: stageRow.state_ === "failed" ? "close" : "check"
                                size: 16
                                strokeWidth: 2.2
                                color: stageRow.state_ === "failed" ? UI.Style.warning
                                    : UI.Style.dark ? "#8fd3a8" : "#2f7a4f"
                            }

                            UI.UpdateOrbit {
                                anchors.fill: parent
                                visible: stageRow.state_ === "active"
                                running: visible && !UI.Style.reducedMotion
                                stage: "checking"
                                color: UI.Style.accent
                            }

                            Rectangle {
                                anchors.centerIn: parent
                                visible: stageRow.state_ === "pending"
                                width: 6
                                height: 6
                                radius: 3
                                color: UI.Style.inkSubtle
                                opacity: 0.6
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            UI.Label {
                                Layout.fillWidth: true
                                text: stageRow.modelData.title
                                size: 13
                                font.weight: stageRow.state_ === "active" ? UI.Style.weightSemiBold : UI.Style.weightRegular
                                color: stageRow.state_ === "active" ? UI.Style.ink
                                    : stageRow.state_ === "pending" ? UI.Style.inkSubtle
                                    : UI.Style.inkMuted
                                wrapMode: Text.WordWrap
                            }

                            UI.Label {
                                Layout.fillWidth: true
                                visible: text.length > 0
                                text: stageRow.modelData.hint
                                size: 12.5
                                color: UI.Style.inkMuted
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }
            }

            UI.Label {
                Layout.fillWidth: true
                Layout.topMargin: 2
                text: qsTr("Save your work while this runs. Once it finishes, apps may not open until the PC restarts.")
                size: 13
                color: UI.Style.inkMuted
                wrapMode: Text.WordWrap
            }

            UI.LinkButton {
                Layout.leftMargin: -4
                Layout.topMargin: 2
                text: progressCard.details ? qsTr("Hide details") : qsTr("Show details")
                onClicked: progressCard.details = !progressCard.details
            }

            // What apt, dkms and dracut say, newest at the bottom; it stays
            // at the bottom as lines come in unless scrolled up to read.
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 208
                visible: progressCard.details
                radius: 8
                color: UI.Style.dark ? Qt.rgba(9 / 255, 11 / 255, 15 / 255, 0.45) : UI.Style.tone(0.04)
                border.width: 1
                border.color: UI.Style.tone(0.06)

                Flickable {
                    id: logView
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 6
                    anchors.topMargin: 12
                    anchors.bottomMargin: 12
                    clip: true
                    contentWidth: width
                    contentHeight: Math.max(height, logText.implicitHeight)
                    boundsBehavior: Flickable.StopAtBounds
                    T.ScrollBar.vertical: UI.ScrollBar {}

                    property bool following: true
                    function toEnd() {
                        if (following) {
                            contentY = Math.max(0, contentHeight - height);
                        }
                    }
                    onMovementEnded: following = contentY >= contentHeight - height - 4
                    onContentHeightChanged: toEnd()
                    onHeightChanged: toEnd()
                    onVisibleChanged: if (visible) {
                        following = true;
                        toEnd();
                    }

                    Text {
                        id: logText
                        width: logView.width - 8
                        y: Math.max(0, logView.height - implicitHeight)
                        text: Graphics.log
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        lineHeightMode: Text.FixedHeight
                        lineHeight: 17
                        font.family: "Cascadia Mono"
                        font.pixelSize: 12
                        color: UI.Style.inkMuted
                    }
                }
            }
        }
    }


    UI.Card {
        Layout.fillWidth: true
        visible: Graphics.hasNvidia && !Graphics.busy && Graphics.restartNeeded

        Column {
            width: parent.width

            UI.SettingRow {
                iconName: "restart"
                title: Graphics.nvidiaInstalled && Graphics.driverKeyTrusted
                    ? qsTr("Restart to finish · No MOK code needed")
                    : qsTr("Restart to finish")
                description: Graphics.nvidiaInstalled
                    ? (Graphics.driverKeyTrusted ? qsTr("Secure Boot already trusts this driver key.") + " " : "")
                        + qsTr("Restart now. Apps may not open until you do. If the desktop does not appear with NVIDIA's driver, leave the PC on. Prism OS puts the open driver back and restarts by itself within a few minutes.")
                    : qsTr("Restart now: apps may not open until you do. The PC starts with the open driver.")

                UI.Button {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Restart now")
                    onClicked: Graphics.restart()
                }
            }
        }
    }
}
