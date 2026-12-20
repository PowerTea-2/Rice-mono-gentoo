import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core

// The wallpaper (one per screen), on the background layer under
// everything. Unmapped while it's black: Hyprland's black background shows
// and nothing is drawn. Clicks pass through to the desktop.
PanelWindow {
    id: win

    required property ShellScreen modelData

    screen: modelData
    visible: view.showing
    color: "black"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "mono-slate-wallpaper"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    WallpaperView {
        id: view
        anchors.fill: parent
        decodeSize: Qt.size(win.modelData.width, win.modelData.height)
    }
}
