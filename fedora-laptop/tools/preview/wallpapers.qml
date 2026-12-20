import QtQuick
import QtQuick.Window
import qs.core
import qs.services
import qs.panels.launcher

// Preview: launcher in wallpaper mode: black, a folder of generated images
// (yours) and the MONO SLATE ones from dotfiles/wallpapers.
Window {
    width: 1000
    height: 620
    visible: true
    color: "#1c1f24"

    Component.onCompleted: {
        const dir = Qt.resolvedUrl("fakewalls").toString().replace("file://", "");
        const ours = Qt.resolvedUrl("../../dotfiles/wallpapers").toString().replace("file://", "");
        const names = ["ember", "fog-grid", "graphite-dunes", "ink", "night-slate", "paper-white", "red-signal"];
        Config.wallpaper.path = ours + "/dot-ring.png";
        Wallpapers.entries = Wallpapers.parse(names.map(n => dir + "/" + n + ".png").join("\n") + "\n--\n"
            + ["dot-grid", "dot-horizon", "dot-ring", "dot-wave"].map(n => ours + "/" + n + ".png").join("\n") + "\n");
        ShellState.launcherMode = "wallpapers";
        content.reset();
    }

    LauncherContent {
        id: content
        anchors.horizontalCenter: parent.horizontalCenter
        y: 40
    }
}
