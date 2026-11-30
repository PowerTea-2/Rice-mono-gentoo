import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core

// Settings overlay: centered panel over a light scrim on the focused monitor.
// Changes apply live, so the desktop stays visible behind it.
PanelWindow {
    id: win

    readonly property bool open: ShellState.overlay === "settings"
    property real progress: 0

    function focusedScreen() {
        const name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        const screens = Quickshell.screens;
        for (let i = 0; i < screens.length; i++)
            if (screens[i].name === name) return screens[i];
        return screens.length > 0 ? screens[0] : null;
    }

    onOpenChanged: {
        if (open) {
            screen = focusedScreen();
            panel.focusPanel();
        }
        progress = open ? 1 : 0;
    }

    visible: open || progress > 0
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Normal
    color: "transparent"

    WlrLayershell.namespace: "mono-slate-settings"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    BackgroundEffect.blurRegion: Config.appearance.blur && win.open ? blurRegion : null
    Region { id: blurRegion; item: panel }

    Behavior on progress {
        NumberAnimation {
            duration: win.open ? Motion.panel : Motion.dismiss
            easing.type: Easing.BezierSpline
            easing.bezierCurve: win.open ? Motion.curveEnter : Motion.curveExit
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.color.background
        opacity: 0.25 * win.progress

        MouseArea {
            anchors.fill: parent
            enabled: win.open
            onClicked: ShellState.closeOverlay()
        }
    }

    SettingsContent {
        id: panel
        anchors.centerIn: parent
        progress: win.progress
        onCloseRequested: ShellState.closeOverlay()
        MouseArea { anchors.fill: parent; z: -1 }
    }
}
