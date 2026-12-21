// Plasma 6.3 loads the on-screen display only from the shell package, not
// from the look-and-feel package, so this stands in for the shell's own
// Osd.qml (diverted by prismos-overlays' preinst) and loads the Prism OS one.
import QtQuick
import "file:///usr/share/plasma/look-and-feel/org.prismos.desktop/contents/osd" as PrismOS

PrismOS.Osd {}
