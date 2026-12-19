import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core

// Launcher overlay. A single full-screen layer surface on the focused
// monitor: the scrim catches clicks outside the card (dismiss), and the
// surface takes exclusive keyboard focus only while open.
PanelWindow {
    id: win

    readonly property bool open: ShellState.overlay === "launcher"
    property real progress: 0

    onOpenChanged: {
        if (open) {
            // Chosen once per opening so the launcher never jumps monitors.
            screen = ShellState.focusedScreen();
            content.reset();
        }
        progress = open ? 1 : 0;
    }

    // Stay mapped until the exit animation finishes.
    visible: open || progress > 0

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "mono-slate-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Blur only behind the card, not the whole screen.
    BackgroundEffect.blurRegion: Config.appearance.blur && win.open ? blurRegion : null
    Region { id: blurRegion; item: content; radius: Theme.radius }

    Behavior on progress {
        NumberAnimation {
            duration: win.open ? Motion.launcher : Motion.dismiss
            easing.type: Easing.BezierSpline
            easing.bezierCurve: win.open ? Motion.curveEnter : Motion.curveExit
        }
    }

    // Scrim: dims the desktop and dismisses on click.
    Rectangle {
        anchors.fill: parent
        color: Theme.color.background
        opacity: Math.max(0, Math.min(0.8, Config.launcher.scrim)) * win.progress

        MouseArea {
            anchors.fill: parent
            enabled: win.open
            onClicked: ShellState.closeOverlay()
        }
    }

    LauncherContent {
        id: content

        anchors.horizontalCenter: parent.horizontalCenter
        // Upper third: close to where the eye already is after hitting a key.
        y: Math.round(parent.height * 0.18)
        progress: win.progress
        onCloseRequested: ShellState.closeOverlay()

        // Swallow clicks on the card so they don't reach the scrim.
        MouseArea {
            anchors.fill: parent
            z: -1
        }
    }
}
