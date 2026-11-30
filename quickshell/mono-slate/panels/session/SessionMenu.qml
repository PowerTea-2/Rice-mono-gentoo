import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core

// Session menu overlay: full screen on the focused monitor, dark scrim,
// click outside the tiles to cancel, exclusive keyboard while open.
PanelWindow {
    id: win

    readonly property bool open: ShellState.overlay === "session"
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
            content.reset();
        }
        progress = open ? 1 : 0;
    }

    visible: open || progress > 0
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "mono-slate-session"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    BackgroundEffect.blurRegion: Config.appearance.blur && win.open ? blurRegion : null
    Region { id: blurRegion; item: scrim }

    Behavior on progress {
        NumberAnimation {
            duration: win.open ? Motion.panel : Motion.dismiss
            easing.type: Easing.BezierSpline
            easing.bezierCurve: win.open ? Motion.curveEnter : Motion.curveExit
        }
    }

    Rectangle {
        id: scrim
        anchors.fill: parent
        color: Theme.color.background
        opacity: 0.72 * win.progress

        MouseArea {
            anchors.fill: parent
            enabled: win.open
            onClicked: ShellState.closeOverlay()
        }
    }

    SessionContent {
        id: content
        anchors.centerIn: parent
        progress: win.progress
        onCloseRequested: ShellState.closeOverlay()

        // Clicks between tiles shouldn't cancel.
        MouseArea { anchors.fill: parent; z: -1 }
    }
}
