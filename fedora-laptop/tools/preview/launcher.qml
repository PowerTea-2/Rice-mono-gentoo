import QtQuick
import QtQuick.Window
import qs.core
import qs.panels.launcher

// Preview: launcher card over a dimmed stand-in wallpaper.
// QUERY env var sets the search text.
Window {
    width: 1000
    height: 620
    visible: true
    color: "#000"

    // Stand-in wallpaper: the laptop default, true black (OLED).
    Rectangle { anchors.fill: parent; color: "#000000" }

    Rectangle {
        anchors.fill: parent
        color: Theme.color.background
        opacity: Config.launcher.scrim
    }

    LauncherContent {
        id: content
        anchors.horizontalCenter: parent.horizontalCenter
        y: 40
        Component.onCompleted: {
            reset();
            text = Qt.application.arguments.length > 0 ? (previewQuery || "") : "";
        }
    }
}
