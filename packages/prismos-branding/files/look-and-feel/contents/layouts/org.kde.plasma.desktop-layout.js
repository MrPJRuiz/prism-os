// Still Light keeps the native shell widgets in one centered run.
// Expanding spacers bound the entire dock, including status controls.
// Each desktop is already the Prism OS desktop (org.prismos.desktop, its icons
// and right-click menu): Plasma made it from the look-and-feel defaults
// before this script ran, and a script cannot change a desktop's kind. Only
// the wallpaper underneath is set here.
var desktops = desktopsForActivity(currentActivity());
for (var i = 0; i < desktops.length; i++) {
    var desk = desktops[i];
    desk.currentConfigGroup = ["General"];
    desk.writeConfig("showIcons", false);
    desk.wallpaperPlugin = "org.kde.image";
    desk.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    desk.writeConfig("Image", "file:///usr/share/wallpapers/PrismOS/");
}

var bar = new Panel;
bar.location = "bottom";
bar.lengthMode = "fill";
bar.floating = false;
bar.hiding = "none";
// The docked bar is 52 px; floating pills (62 px, 14 px above the screen
// edge) make it 76.
bar.height = 76;

// Where Windows 11 puts its weather. It keeps 8 px from the screen edge
// itself, so no spacer goes before it: Settings takes the leftmost spacer to
// be the one that centres the apps.
bar.addWidget("org.prismos.winmode");

// Two expanding spacers either side of the centre group let Plasma centre it
// on the screen rather than in the space left of the tray.
var leftSpacer = bar.addWidget("org.kde.plasma.panelspacer");
leftSpacer.currentConfigGroup = ["General"];
leftSpacer.writeConfig("expanding", "true");

var start = bar.addWidget("org.prismos.start");
start.currentConfigGroup = ["General"];
start.writeConfig("icon", "prismos-start");

var tasks = bar.addWidget("org.prismos.tasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", [
    "applications:org.prismos.files.desktop",
    "applications:chromium.desktop",
    "applications:org.prismos.music.desktop",
    "applications:org.prismos.terminal.desktop",
    "applications:org.prismos.settings.desktop",
    "applications:org.kde.gwenview.desktop",
    "applications:org.prismos.notes.desktop"
]);
// A small speaker on apps playing sound, which mutes them when clicked.
tasks.writeConfig("indicateAudioStreams", "true");

// The camera and microphone lights, left of the shield. They take no room
// until an app uses one or one is switched off.
bar.addWidget("org.prismos.lights");
// The install ring, only there while an install's card is hidden.
bar.addWidget("org.prismos.installs");
bar.addWidget("org.prismos.protected");
// Only there while an update downloads or installs.
bar.addWidget("org.prismos.updates");

// The design leaves 2 px between items in the status pill against the
// panel's 4, so this divider takes the difference out of its own margins.
var statusDivider = bar.addWidget("org.prismos.divider");
statusDivider.currentConfigGroup = ["General"];
statusDivider.writeConfig("lineHeight", "24");
statusDivider.writeConfig("sideMargin", "2");

// App status icons, with a Windows-style overflow; Plasma's own tray is not
// loaded at all, so its network, volume and notification widgets can never
// appear twice.
bar.addWidget("org.prismos.tray");

// The linked phone, next to Wi-Fi, sound and battery, and only there once a
// phone is paired (Settings > Phone).
bar.addWidget("org.prismos.phone");
// The keyboard language, as on Windows 11. It takes no room unless turned
// on in Settings > Personalisation > Taskbar with more than one keyboard.
bar.addWidget("org.prismos.inputindicator");
// Arranged windows: shows only while the desktop in use is arranged.
bar.addWidget("org.prismos.arrange");
bar.addWidget("org.prismos.quicksettings");
bar.addWidget("org.prismos.clock");

var rightSpacer = bar.addWidget("org.kde.plasma.panelspacer");
rightSpacer.currentConfigGroup = ["General"];
rightSpacer.writeConfig("expanding", "true");

// Plasma 6 dropped the switch that locks the whole bar, but each widget can
// still be locked on its own. Locked widgets lose "Configure…", "Add widgets"
// and "Show panel configuration" from their right-click menus, so the bar
// cannot be taken apart by accident, while pinning and unpinning apps keeps
// working (the task manager only refuses that when an administrator locks
// the system).
//
// Widgets given settings above are reloaded from their settings group when
// this script ends, which would unlock them again, so the lock is written
// there too.
bar.locked = true;
var barWidgets = bar.widgets();
for (var w = 0; w < barWidgets.length; w++) {
    barWidgets[w].currentConfigGroup = [];
    barWidgets[w].writeConfig("immutability", 2);
    barWidgets[w].locked = true;
}
