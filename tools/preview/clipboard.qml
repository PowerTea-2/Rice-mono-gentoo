import QtQuick
import QtQuick.Window
import qs.core
import qs.services
import qs.panels.launcher

// Preview: launcher in clipboard mode, fed real `cliphist list` line shapes.
Window {
    width: 1000
    height: 620
    visible: true
    color: "#1c1f24"

    Component.onCompleted: {
        ShellState.launcherMode = "clipboard";
        const lines = [
            "42\thttps://github.com/PowerTea-2/Rice-mono-gentoo",
            "41\t[[ binary data 1.2 MiB png 1920x1080 ]]",
            "40\tgit -C ~/src/rice-mono-gentoo pull && ~/.local/bin/mono-slate-shell restart",
            "39\temerge -av gui-apps/quickshell",
            "38\t[[ binary data 84 KiB jpeg 640x480 ]]",
            "37\tTechnology, without the noise.",
        ];
        Clipboard.entries = lines.map(Clipboard.parse);
    }

    LauncherContent {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 40
    }
}
