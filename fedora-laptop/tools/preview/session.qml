import QtQuick
import QtQuick.Window
import qs.core
import qs.services
import qs.panels.session

// Preview: session menu. QUERY=armed shows the confirmation state.
Window {
    width: 900
    height: 480
    visible: true
    color: "#000"

    // Stand-in wallpaper: the laptop default, true black (OLED).
    Rectangle { anchors.fill: parent; color: "#000000" }
    Rectangle { anchors.fill: parent; color: Theme.color.background; opacity: 0.72 }

    SessionContent {
        id: content
        anchors.centerIn: parent
        Component.onCompleted: {
            SystemInfo.hostname = "fedora";
            SystemInfo.uptime = 11520;
            if (previewQuery === "armed") { current = 4; armed = "shutdown"; }
            else current = 0;
        }
    }
}
