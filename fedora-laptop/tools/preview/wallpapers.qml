import QtQuick
import QtQuick.Window
import qs.core
import qs.services
import qs.panels.launcher

// Preview: launcher in wallpaper mode over a folder of generated images.
Window {
    width: 1000
    height: 620
    visible: true
    color: "#1c1f24"

    Component.onCompleted: {
        const dir = Qt.resolvedUrl("fakewalls").toString().replace("file://", "");
        const names = ["ember", "fog-grid", "graphite-dunes", "ink", "night-slate", "paper-white", "red-signal"];
        Wallpapers.current = dir + "/graphite-dunes.png";
        Wallpapers.entries = names.map(n => ({ kind: "wallpaper", path: dir + "/" + n + ".png", name: n, detail: "PNG" }));
        ShellState.launcherMode = "wallpapers";
        content.reset();
    }

    LauncherContent {
        id: content
        anchors.horizontalCenter: parent.horizontalCenter
        y: 40
    }
}
