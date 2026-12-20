import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core

// Mission Control (OverviewContent) on the focused monitor. Four fingers up
// opens it and it follows the fingers (OverviewMotion); four fingers down,
// Esc or a click on the background close it. Super+O toggles it.
//
// On the overlay layer, so it covers fullscreen windows and the bar. The
// window maps only while there's something to draw and takes input only
// once fully open.
PanelWindow {
    id: win

    OverviewMotion { id: motion }

    // Mapped on demand, after the screen is picked: a mapped layer surface
    // can't move to another output.
    visible: false
    Connections {
        target: motion
        function onShownChanged() { win.syncShown(); }
        function onOpenChanged() { if (motion.open) Qt.callLater(content.focusPanel); }
    }
    function syncShown() {
        if (motion.shown && !visible) {
            screen = ShellState.focusedScreen();
            visible = true;
        } else if (!motion.shown && visible) {
            visible = false;
        }
    }

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "mono-slate-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: motion.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Click-through until fully open (and while it closes).
    mask: Region {
        width: content.interactive ? win.width : 0
        height: content.interactive ? win.height : 0
    }

    OverviewContent {
        id: content

        anchors.fill: parent
        monitor: Hyprland.monitorFor(win.screen)
        progress: motion.progress
        interactive: motion.open && !motion.tracking
        active: win.visible
        onCloseRequested: ShellState.closeOverlay()
    }
}
