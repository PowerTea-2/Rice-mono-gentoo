import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core

// Dashboard host: a top-layer surface covering the focused monitor below the
// bar (it respects the bar's exclusive zone, so the bar stays clickable).
// Clicks outside the panel close it; keyboard focus is exclusive while open.
PanelWindow {
    id: win

    readonly property bool open: ShellState.dashboardOpen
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

    WlrLayershell.namespace: "mono-slate-dashboard"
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

    // Transparent click-catcher: dismiss on any click outside the panel.
    MouseArea {
        anchors.fill: parent
        enabled: win.open
        onClicked: ShellState.closeOverlay()
    }

    DashboardContent {
        id: panel

        anchors { top: parent.top; right: parent.right; topMargin: Theme.space.m; rightMargin: Theme.space.m }
        maxHeight: win.height - Theme.space.m * 2
        progress: win.progress
        onCloseRequested: ShellState.closeOverlay()

        // Clicks on the panel's background must not reach the catcher.
        MouseArea { anchors.fill: parent; z: -1 }
    }
}
