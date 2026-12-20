// Report focus and mode changes, including games that enter fullscreen
// after activating their window. Never send titles or command lines.
function update() {
    const w = workspace.activeWindow;
    const id = w && w.normalWindow && !w.minimized ? String(w.pid) : "0";
    callDBus("org.prismos.GameIdle", "/GameIdle", "org.prismos.GameIdle",
             "Focus", id, w && w.fullScreen ? "full" : "window");
}
function track(w) {
    w.fullScreenChanged.connect(update);
    w.minimizedChanged.connect(update);
}
workspace.windowList().forEach(track);
workspace.windowAdded.connect(track);
workspace.windowActivated.connect(update);
workspace.windowRemoved.connect(update);
update();
